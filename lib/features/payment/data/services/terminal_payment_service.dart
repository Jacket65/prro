import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:meta/meta.dart';
import 'package:prro/core/config/payment_config.dart';
import 'package:prro/core/utils/uuid.dart';
import 'package:prro/features/payment/data/models/payment_request.dart';
import 'package:prro/features/payment/data/models/payment_result.dart';
import 'package:prro/features/payment/data/services/deep_link_service.dart';
import 'package:prro/features/payment/data/services/terminal_launcher.dart';
import 'package:prro/features/payment/domain/payment_exceptions.dart';
import 'package:prro/features/payment/domain/repositories/payment_repository_i.dart';
import 'package:prro/features/payment/domain/repositories/terminal_payment_service_i.dart';
import 'package:talker/talker.dart';

/// Implementation of [TerminalPaymentServiceI].
@Injectable(as: TerminalPaymentServiceI)
class TerminalPaymentService implements TerminalPaymentServiceI {
  TerminalPaymentService({
    required this._paymentRepository,
    required this._terminalLauncher,
    required this._deepLinkService,
    required this._talker,
  });

  final PaymentRepositoryI _paymentRepository;
  final TerminalLauncherI _terminalLauncher;
  final DeepLinkServiceI _deepLinkService;
  final Talker _talker;

  /// Id of the currently active payment session, or `null` when no payment is
  /// in progress.
  ///
  /// Set synchronously at the very top of [startPayment] (before the first
  /// `await`) so a concurrent call observes a non-null guard and is rejected.
  /// It is also used as the correlation id the terminal must echo in its
  /// callback `orderId`; a mismatch is rejected as a stale/unknown callback.
  /// Cleared in the `finally` block once the flow terminates.
  String? _activeSessionId;

  /// Completer for the in-flight [startPayment] future, or `null` when idle.
  ///
  /// Hoisted to an instance field so [cancelPayment] can complete it with a
  /// [TerminalPaymentCancelledException] from outside the method. Assigned
  /// right after `_activeSessionId` is set (before the first `await`) and
  /// nulled in the `finally` block.
  Completer<String>? _completer;

  /// The id of the in-flight payment session, or `null` when idle.
  /// Used as the single-active-session guard and by tests to correlate the
  /// callback they emit with the launched session.
  String? get activeSessionId => _activeSessionId;

  Duration _paymentTimeout = PaymentConfig.paymentTimeout;

  /// Callback timeout (defaults to [PaymentConfig.paymentTimeout]).
  Duration get paymentTimeout => _paymentTimeout;

  /// Overrides the callback timeout (used by tests).
  @visibleForTesting
  set paymentTimeout(Duration timeout) => _paymentTimeout = timeout;

  @override
  Future<PaymentResult> startPayment(CreatePaymentRequest request) async {
    if (_activeSessionId != null) {
      throw const PaymentAlreadyInProgressException(
        'A payment is already in progress. '
        'Complete or cancel the current payment before starting a new one.',
      );
    }

    // Fresh correlation id per session. The terminal must echo this back in its
    // callback `orderId`; a mismatch (or a callback from a previous session) is
    // rejected. Generated synchronously before the first `await` so a
    // concurrent [startPayment] call observes a non-null guard and is
    // rejected.
    final sessionId = uuidV4();
    _activeSessionId = sessionId;

    _talker
      ..info('🔵 [Terminal Payment] Starting payment flow: $request')
      // Step 1: Create payment token
      ..info('🔵 [Terminal Payment] Creating payment token...');

    // Subscribe before launching the terminal so we never miss an immediate
    // redirect. The subscription is owned locally and always torn down in the
    // `finally` block. The callback timeout starts only after the terminal
    // launches successfully.
    final completer = Completer<String>();
    _completer = completer;
    // A cancellation (or timeout) may complete this completer before the main
    // `await completer.future` below is reached (e.g. while the token is still
    // being created). Attach a listener that *actually swallows* the outcome so
    // a premature completion can never surface as an unhandled zone error.
    // `Future.ignore()` would NOT work here — it only discards the value and
    // still propagates errors. The main `await` still receives the outcome
    // when it attaches (a completer's future may have multiple listeners).
    unawaited(
      completer.future.then((_) {}, onError: (Object _, StackTrace? _) {}),
    );
    Timer? timer;
    StreamSubscription<Uri>? subscription;
    // Distinguishes a failure before the terminal app was launched (provably
    // no card charge) from any post-launch failure (charge outcome unknown).
    var terminalLaunched = false;

    try {
      final token = await _paymentRepository.createPaymentToken(request);
      _talker.info('🟢 [Terminal Payment] Token received');

      await _deepLinkService.init();

      subscription = _deepLinkService.onDeepLink.listen(
        (uri) {
          if (completer.isCompleted) return;

          try {
            final transactionId = _validateCallback(uri, sessionId);

            completer.complete(transactionId);
          } catch (e, st) {
            if (!completer.isCompleted) {
              completer.completeError(e, st);
            }
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!completer.isCompleted) {
            completer.completeError(error, stackTrace);
          }
        },
      );

      // Launch the terminal only if the payment has not already been resolved
      // (e.g. a cancellation or a rare immediate callback that arrived before
      // launch). If a successful callback already completed the completer we
      // skip launching the terminal entirely; if a cancellation already
      // completed it, the `await` below re-throws and we never verify.
      if (!completer.isCompleted) {
        _talker.info('🔵 [Terminal Payment] Launching PrivatBank Terminal...');
        await _terminalLauncher.launchTerminal(
          jwtToken: token.token,
          amount: request.amount,
          currency: request.currency,
          orderId: sessionId,
          merchantId: request.metadata?['merchantId']?.toString(),
        );
        terminalLaunched = true;
        _talker.info('🟢 [Terminal Payment] Terminal launched successfully');

        // Only arm the callback timeout if the payment is still unresolved
        // (a cancellation that arrived during `launchTerminal` would otherwise
        // allocate a timer that immediately no-ops).
        if (!completer.isCompleted) {
          timer = Timer(_paymentTimeout, () {
            if (!completer.isCompleted) {
              completer.completeError(
                const PaymentCallbackTimeoutException(
                  'Час очікування оплати вийшов. Спробуйте ще раз.',
                ),
              );
            }
          });
        }
      }

      _talker.info('🔵 [Terminal Payment] Waiting for payment callback...');

      // Resolves exactly once: via a successful callback, a terminal-reported
      // failure/cancellation, the timeout, or a cashier cancel. After this
      // point `completer.isCompleted` is true, so a late cancel/payment cannot
      // flip a committed/verifying payment into a cancellation.
      final transactionId = await completer.future;
      _talker
        ..info(
          '🟢 [Terminal Payment] Callback received, '
          'transactionId: $transactionId',
        )
        // Step 4: Verify payment
        ..info('🔵 [Terminal Payment] Verifying payment...');

      // The backend verification is the single source of truth: success is
      // taken solely from the `verifyPayment` result, never from the callback
      // status.
      final result = await _paymentRepository.verifyPayment(transactionId);
      _talker.info('🟢 [Terminal Payment] Verification complete: $result');

      return result;
    } on TerminalLaunchException catch (e) {
      _talker.error('🔴 [Terminal Payment] Failed to launch terminal', e);
      throw TerminalLaunchFailedException(e.message);
    } on TerminalPaymentCancelledException {
      _talker.warning(
        '🟡 [Terminal Payment] Payment cancelled by terminal/user',
      );
      rethrow;
    } on TerminalPaymentException {
      // Domain exceptions already carry a reason; propagate unchanged so the
      // handler maps them.
      rethrow;
    } on Object catch (e, st) {
      // Anything else (repository/network/deep-link failures, the subscription
      // stream error that reached `await completer.future`, etc.) is an
      // unexpected internal error. Translate so no implementation-specific
      // exception crosses the boundary. A failure before the terminal was
      // launched is provably no-charge; after launch the outcome is unknown.
      _talker.error('🔴 [Terminal Payment] Unexpected payment error', e, st);
      throw PaymentOperationException(
        'Сталася неочікувана помилка оплати.',
        terminalLaunched
            ? PaymentFailureReason.unknown
            : PaymentFailureReason.terminalNotLaunched,
        cause: e,
        stackTrace: st,
      );
    } finally {
      // Defensive: only reset the guard if this invocation owns the session we
      // are tearing down, so a newer (impossible under the single-active
      // guard, but defensive) session is never clobbered.
      if (_activeSessionId == sessionId) {
        _activeSessionId = null;
        _completer = null;
      }
      timer?.cancel();
      await subscription?.cancel();
      await _deepLinkService.dispose();
    }
  }

  @override
  void cancelPayment() {
    final completer = _completer;
    if (_activeSessionId != null &&
        completer != null &&
        !completer.isCompleted) {
      completer.completeError(
        const TerminalPaymentCancelledException(
          'Оплату скасовано у терміналі.',
        ),
        StackTrace.current,
      );
    }
  }

  /// Validates an incoming callback URI and returns its transaction id.
  ///
  /// Throws:
  /// - [TerminalPaymentCancelledException] when the terminal reports
  ///   cancellation.
  /// - [PaymentTerminalFailureException] when the terminal reports a failure
  ///   without a usable transaction id.
  /// - [InvalidCallbackException] for any other malformed / untrusted callback.
  String _validateCallback(Uri uri, String sessionId) {
    if (!PaymentConfig.isCallback(uri)) {
      throw const InvalidCallbackException(
        'Callback URI does not match the expected payment scheme/host.',
      );
    }

    final params = uri.queryParameters;

    final callbackOrderId = params['orderId'] ?? params['order_id'];

    if (callbackOrderId != sessionId) {
      throw const InvalidCallbackException(
        'Callback orderId does not match the active payment session '
        '(stale/unknown).',
      );
    }
    // Explicit status validation against the callback contract: a missing or
    // unknown `status` is rejected so it can never reach [verifyPayment].
    final status = PaymentStatus.tryParse(params['status']);
    if (status == null) {
      throw const InvalidCallbackException(
        'Callback contains an unknown or missing payment status.',
      );
    }

    switch (status) {
      case PaymentStatus.cancelled:
        throw const TerminalPaymentCancelledException(
          'Оплату скасовано у терміналі.',
        );
      case PaymentStatus.timeout:
        throw const PaymentCallbackTimeoutException(
          'Оплату перервано за таймаутом у терміналі.',
        );
      case PaymentStatus.error:
        final errorCode = params['errorCode'];
        final message = errorCode != null && errorCode.isNotEmpty
            ? 'Помилка терміналу (код: $errorCode).'
            : 'Помилка терміналу.';
        throw PaymentTerminalFailureException(message);
      case PaymentStatus.declined:
        throw const PaymentTerminalFailureException(
          'Термінал відхилив оплату.',
        );
      case PaymentStatus.success:
        break;
    }

    // Only a `success` callback reaches here and must carry a usable id.
    final transactionId = params['transaction_id'] ?? params['transactionId'];

    if (transactionId == null ||
        transactionId.isEmpty ||
        !_isWellFormedTransactionId(transactionId)) {
      throw const InvalidCallbackException(
        'Callback is missing or has an invalid transaction_id.',
      );
    }

    _talker.info(
      '🟢 [Terminal Payment] Extracted transactionId: $transactionId',
    );

    return transactionId;
  }

  /// Returns true when [id] looks like a valid transaction identifier
  /// (6–64 alphanumeric, dash or underscore characters).
  bool _isWellFormedTransactionId(String id) =>
      _transactionIdPattern.hasMatch(id);

  /// Whitelist for transaction id format to reject obviously malformed values.
  final RegExp _transactionIdPattern = RegExp(r'^[A-Za-z0-9_-]{6,64}$');
}
