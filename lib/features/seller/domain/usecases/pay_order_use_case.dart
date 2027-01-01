import 'package:injectable/injectable.dart';
import 'package:prro/core/config/payment_config.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/core/utils/uuid.dart';
import 'package:prro/features/payment/domain/payment_exceptions.dart';
import 'package:prro/features/seller/domain/entities/payment_attempt.dart';
import 'package:prro/features/seller/domain/payment/handlers/cash_payment_handler.dart';
import 'package:prro/features/seller/domain/payment/handlers/terminal_payment_handler.dart';
import 'package:prro/features/seller/domain/payment/pay_order_request.dart';
import 'package:prro/features/seller/domain/payment/payment_method_handler.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';
import 'package:prro/features/seller/domain/repositories/payment_attempt_store_i.dart';

/// Coordinates payment attempts and the order-first payment sequence.
///
/// A payment attempt is persisted before any order is placed, and the active
/// cart is parked in that attempt (leaving an empty active cart for the next
/// sale) immediately before `placeOrder`. Retries/reopened dialogs reuse the
/// attempt's idempotency key and cart snapshot; the snapshot is immutable once
/// pinned.
///
/// Key release rules:
/// * the key stays pinned while the outcome is unknown (timeout, network
///   failure, 409, terminal launched without a definite outcome, unresolved
///   confirm);
/// * the key/attempt is released only after a definite result that safely ends
///   it: sale completed, first-attempt definite no-order failure, or a card
///   attempt that provably never launched the terminal (endpoint unavailable,
///   token failure before launch, launch rejected before opening).
///
/// Owns the single `_activeHandler` so an in-flight payment can be cancelled
/// through [cancel]. This use case is the final boundary before the UI/bloc:
/// failures from `placeOrder` or the handler hooks are translated into
/// [PaymentException] (with [PaymentException.attemptPinned] telling the bloc
/// whether the attempt survived) or [PaymentCancelledException].
@injectable
class PayOrderUseCase {
  PayOrderUseCase({
    required this._ordersRepository,
    required this._attemptStore,
    required CashPaymentHandler cash,
    required TerminalPaymentHandler terminal,
    required this._paymentConfig,
  }) : _handlers = [cash, terminal];

  final OrdersRepositoryI _ordersRepository;
  final PaymentAttemptStoreI _attemptStore;
  final List<PaymentMethodHandler> _handlers;
  final PaymentConfig _paymentConfig;

  /// The handler for the currently in-flight payment, or `null` when idle.
  PaymentMethodHandler? _activeHandler;

  PaymentAttempt? _currentAttempt;

  /// The attempt most recently created/retried by this use case, or `null`
  /// when no attempt is currently pinned/active.
  PaymentAttempt? get currentAttempt => _currentAttempt;

  /// Reserves (or refreshes) the draft attempt for the current active cart.
  ///
  /// The key is minted once per sale and reused when the dialog is closed and
  /// reopened. The cart stays editable while the attempt is a draft.
  Future<PaymentAttempt> ensureDraft({
    PaymentMethod method = PaymentMethod.cash,
  }) async {
    final products = List<Product>.unmodifiable(_ordersRepository.products);
    if (products.isEmpty) {
      throw const PaymentException('Кошик порожній.');
    }
    final totalKopecks = kopecksFromDecimal(_ordersRepository.totalPrice);
    final effectiveMethod = _normalizeMethod(method);
    final existing = _attemptStore.latestDraft();
    if (existing != null) {
      final updated = existing.copyWith(
        method: effectiveMethod,
        cartSnapshot: products,
        totalKopecks: totalKopecks,
        tenderedKopecks: totalKopecks,
        updatedAt: DateTime.now(),
      );
      await _attemptStore.save(updated);
      _currentAttempt = _attemptStore.read(updated.attemptId) ?? updated;
      return _currentAttempt!;
    }

    final now = DateTime.now();
    final attempt = PaymentAttempt(
      attemptId: uuidV4(),
      idempotencyKey: uuidV4(),
      method: effectiveMethod,
      cartSnapshot: products,
      totalKopecks: totalKopecks,
      tenderedKopecks: totalKopecks,
      ownerUsername: '',
      hadAmbiguousOutcome: false,
      status: PaymentAttemptStatus.draft,
      createdAt: now,
      updatedAt: now,
    );
    await _attemptStore.save(attempt);
    _currentAttempt = _attemptStore.read(attempt.attemptId) ?? attempt;
    return _currentAttempt!;
  }

  /// Updates a draft's method; refuses to change a pinned attempt's method.
  Future<PaymentAttempt> selectDraftMethod(
    String attemptId,
    PaymentMethod method,
  ) async {
    final attempt = _attemptStore.read(attemptId);
    if (attempt == null) {
      throw const PaymentException('Не вдалося знайти спробу оплати.');
    }
    final effective = _normalizeMethod(method);
    if (attempt.isLocked) {
      if (effective != attempt.method) {
        throw const PaymentException(
          'Спосіб оплати не можна змінити, доки результат попередньої оплати '
          'невідомий.',
          attemptPinned: true,
        );
      }
      _currentAttempt = attempt;
      return attempt;
    }
    final updated = attempt.copyWith(
      method: effective,
      updatedAt: DateTime.now(),
    );
    await _attemptStore.save(updated);
    _currentAttempt = _attemptStore.read(updated.attemptId) ?? updated;
    return _currentAttempt!;
  }

  /// Drops the draft attempt (no order has been placed for it yet).
  Future<void> discardDraft([String? attemptId]) async {
    final drafts = attemptId == null
        ? _attemptStore
              .list()
              .where((a) => a.status == PaymentAttemptStatus.draft)
              .toList()
        : [
            if (_attemptStore.read(attemptId)?.status ==
                PaymentAttemptStatus.draft)
              _attemptStore.read(attemptId)!,
          ];
    for (final draft in drafts) {
      await _attemptStore.remove(draft.attemptId);
      if (_currentAttempt?.attemptId == draft.attemptId) {
        _currentAttempt = null;
      }
    }
  }

  /// Recovers persisted attempts on screen creation/app restart before cart
  /// edits or payment are allowed.
  ///
  /// Drafts are definite no-order records: restore their snapshot into an
  /// empty active cart and release them. Anything that may have reached the
  /// server (`placing`/`orderCreated`/`unresolved`) stays pinned as unresolved
  /// with `hadAmbiguousOutcome` set; its snapshot is never restored into the
  /// live cart automatically.
  Future<void> recover() async {
    for (final attempt in _attemptStore.list()) {
      switch (attempt.status) {
        case PaymentAttemptStatus.draft:
          if (_ordersRepository.products.isEmpty) {
            _ordersRepository.restoreProducts(attempt.cartSnapshot);
            await _attemptStore.remove(attempt.attemptId);
            if (_currentAttempt?.attemptId == attempt.attemptId) {
              _currentAttempt = null;
            }
          } else {
            _currentAttempt = attempt;
          }
        case PaymentAttemptStatus.placing:
          final pinned = attempt.copyWith(
            status: PaymentAttemptStatus.unresolved,
            hadAmbiguousOutcome: true,
            updatedAt: DateTime.now(),
          );
          await _attemptStore.save(pinned);
          _currentAttempt = _attemptStore.read(attempt.attemptId) ?? pinned;
        case PaymentAttemptStatus.orderCreated:
        case PaymentAttemptStatus.unresolved:
          if (!attempt.hadAmbiguousOutcome) {
            final pinned = attempt.copyWith(
              status: PaymentAttemptStatus.unresolved,
              hadAmbiguousOutcome: true,
              updatedAt: DateTime.now(),
            );
            await _attemptStore.save(pinned);
            _currentAttempt = _attemptStore.read(attempt.attemptId) ?? pinned;
          } else {
            _currentAttempt ??= attempt;
          }
      }
    }
  }

  Future<OrderReceipt> call(PayOrderRequest request) async {
    final handler = _handlers.firstWhere(
      (h) => h.method == request.method,
      orElse: () => throw const PaymentException('Невідомий спосіб оплати.'),
    );

    if (request.method == PaymentMethod.terminal &&
        !_paymentConfig.terminalPaymentsEnabled) {
      throw const PaymentException(
        PaymentConfig.terminalUnavailableMessage,
        reason: PaymentFailureReason.terminalEndpointUnavailable,
      );
    }

    var attempt = _attemptStore.read(request.attemptId);
    if (attempt == null) {
      // The dialog may still hold an attempt that was released/restored (e.g.
      // a provably-never-launched card attempt). With a live cart, mint a new
      // key for the chosen fallback method; otherwise there is nothing to pay.
      if (_ordersRepository.products.isEmpty) {
        throw const PaymentException('Не вдалося знайти спробу оплати.');
      }
      attempt = await ensureDraft(method: request.method);
    }

    if (attempt.status != PaymentAttemptStatus.draft &&
        request.method != attempt.method) {
      throw const PaymentException(
        'Спосіб оплати не можна змінити, доки результат попередньої оплати '
        'невідомий.',
        attemptPinned: true,
      );
    }

    final isDraft = attempt.status == PaymentAttemptStatus.draft;
    final hadAmbiguousBefore = attempt.hadAmbiguousOutcome;
    late PaymentAttempt parked;
    if (isDraft) {
      final liveProducts = _ordersRepository.products;
      final snapshot = liveProducts.isNotEmpty
          ? List<Product>.unmodifiable(liveProducts)
          : attempt.cartSnapshot;
      final totalKopecks = liveProducts.isNotEmpty
          ? kopecksFromDecimal(_ordersRepository.totalPrice)
          : attempt.totalKopecks;
      parked = attempt.copyWith(
        method: request.method,
        cartSnapshot: snapshot,
        totalKopecks: totalKopecks,
        tenderedKopecks: request.tenderedKopecks,
        status: PaymentAttemptStatus.placing,
        hadAmbiguousOutcome: false,
        updatedAt: DateTime.now(),
      );
      // Persist the attempt (which locks its snapshot/key/method) before the
      // cart is emptied and before any request can reach the server.
      await _attemptStore.save(parked);
      _ordersRepository.clearProducts();
    } else {
      // Retry of a pinned attempt: reuse its key, method and snapshot. The
      // active cart (if any) belongs to a different sale and is untouched.
      parked = attempt.copyWith(
        status: PaymentAttemptStatus.placing,
        updatedAt: DateTime.now(),
      );
      await _attemptStore.save(parked);
    }
    _currentAttempt = _attemptStore.read(parked.attemptId) ?? parked;
    attempt = _currentAttempt!;

    _activeHandler = handler;
    try {
      final paymentRequest = PaymentRequest(
        amountKopecks: attempt.totalKopecks,
        tenderedKopecks: attempt.tenderedKopecks,
        currency: 'UAH',
      );
      try {
        await handler.pay(paymentRequest);
      } on PaymentCancelledException {
        await _pinAttempt(attempt);
        throw const PaymentCancelledException();
      } on PaymentException catch (e) {
        if (attempt.method == PaymentMethod.terminal &&
            e.isTerminalNeverLaunched) {
          await _releaseAttemptAndRestore(attempt);
          throw _withPinned(e, pinned: false);
        }
        await _pinAttempt(attempt);
        throw _withPinned(e, pinned: true);
      }

      final OrderReceipt order;
      try {
        order = await _ordersRepository.placeOrder(
          method: attempt.method,
          tenderedKopecks: attempt.tenderedKopecks,
          idempotencyKey: attempt.idempotencyKey,
          lines: attempt.cartSnapshot,
        );
      } on PaymentCancelledException {
        await _pinAttempt(attempt);
        rethrow;
      } on ShiftClosedException {
        if (!hadAmbiguousBefore) {
          await _releaseAttemptAndRestore(attempt);
          throw const PaymentException(
            'Зміну закрито — відкрийте зміну, щоб продавати.',
            reason: PaymentFailureReason.verificationFailed,
          );
        }
        await _pinAttempt(attempt);
        throw const PaymentException(
          'Не вдалося оформити замовлення.',
          reason: PaymentFailureReason.verificationFailed,
          attemptPinned: true,
        );
      } on ApiException catch (e, st) {
        if (!hadAmbiguousBefore && _isDefiniteNoOrder(e)) {
          await _releaseAttemptAndRestore(attempt);
          throw PaymentException(
            'Не вдалося оформити замовлення.',
            reason: PaymentFailureReason.verificationFailed,
            cause: e,
            stackTrace: st,
          );
        }
        await _pinAttempt(attempt);
        throw PaymentException(
          'Не вдалося оформити замовлення.',
          reason: PaymentFailureReason.verificationFailed,
          cause: e,
          stackTrace: st,
          attemptPinned: true,
        );
      } on Object catch (e, st) {
        await _pinAttempt(attempt);
        throw PaymentException(
          'Не вдалося оформити замовлення.',
          reason: PaymentFailureReason.verificationFailed,
          cause: e,
          stackTrace: st,
          attemptPinned: true,
        );
      }

      if (order.status != 'completed') {
        if (attempt.method == PaymentMethod.terminal) {
          // Persist the order id before the terminal charge/confirm hook so an
          // interruption leaves a resolvable record.
          attempt = await _pinAttempt(
            attempt,
            status: PaymentAttemptStatus.orderCreated,
            ambiguous: attempt.hadAmbiguousOutcome,
            orderId: order.orderId,
          );
        } else {
          // Completed-only success: a non-completed cash receipt keeps the
          // attempt pinned as unresolved.
          attempt = await _pinAttempt(attempt, orderId: order.orderId);
        }
      }

      try {
        final receipt = await handler.afterOrderCreated(order, paymentRequest);
        if (receipt.status == 'completed') {
          await _attemptStore.remove(attempt.attemptId);
          if (_currentAttempt?.attemptId == attempt.attemptId) {
            _currentAttempt = null;
          }
          return receipt;
        }
        // Non-completed receipt is never a success: keep the attempt/record
        // pinned and let the bloc emit the unresolved state.
        await _pinAttempt(attempt, orderId: order.orderId);
        return receipt;
      } on PaymentCancelledException {
        await _pinAttempt(attempt, orderId: order.orderId);
        rethrow;
      } on PaymentException catch (e) {
        if (attempt.method == PaymentMethod.terminal &&
            order.status != 'completed' &&
            e.isTerminalNeverLaunched) {
          await _releaseAttemptAndRestore(attempt);
          throw _withPinned(e, pinned: false);
        }
        await _pinAttempt(attempt, orderId: order.orderId);
        throw _withPinned(e, pinned: true);
      } on Object catch (e, st) {
        await _pinAttempt(attempt, orderId: order.orderId);
        throw PaymentException(
          'Не вдалося завершити оплату.',
          reason: PaymentFailureReason.verificationFailed,
          cause: e,
          stackTrace: st,
          attemptPinned: true,
        );
      }
    } finally {
      _activeHandler = null;
    }
  }

  PaymentMethod _normalizeMethod(PaymentMethod method) {
    if (method == PaymentMethod.terminal &&
        !_paymentConfig.terminalPaymentsEnabled) {
      return PaymentMethod.cash;
    }
    return method;
  }

  bool _isDefiniteNoOrder(ApiException e) {
    final status = e.statusCode;
    if (status == null) return false;
    if (status < 400 || status >= 500) return false;
    if (status == 409 || status == 408 || status == 429) return false;
    return true;
  }

  Future<PaymentAttempt> _pinAttempt(
    PaymentAttempt attempt, {
    PaymentAttemptStatus status = PaymentAttemptStatus.unresolved,
    bool ambiguous = true,
    String? orderId,
  }) async {
    final updated = attempt.copyWith(
      status: status,
      hadAmbiguousOutcome: ambiguous || attempt.hadAmbiguousOutcome,
      orderId: orderId ?? attempt.orderId,
      updatedAt: DateTime.now(),
    );
    await _attemptStore.save(updated);
    final saved = _attemptStore.read(attempt.attemptId) ?? updated;
    _currentAttempt = saved;
    return saved;
  }

  Future<void> _releaseAttemptAndRestore(PaymentAttempt attempt) async {
    await _attemptStore.remove(attempt.attemptId);
    _ordersRepository.restoreProducts(attempt.cartSnapshot);
    if (_currentAttempt?.attemptId == attempt.attemptId) {
      _currentAttempt = null;
    }
  }

  PaymentException _withPinned(PaymentException e, {required bool pinned}) {
    return PaymentException(
      e.message,
      reason: e.reason,
      cause: e.cause,
      stackTrace: e.stackTrace,
      attemptPinned: pinned,
    );
  }

  /// Cancels the in-flight payment, if any. Delegates to the active handler
  /// (a no-op for cash; terminates the terminal session while the charge is in
  /// flight). Safe to call when no payment is active.
  void cancel() => _activeHandler?.cancel();
}
