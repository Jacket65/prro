import 'package:injectable/injectable.dart';
import 'package:prro/core/config/payment_config.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/features/payment/data/models/payment_request.dart';
import 'package:prro/features/payment/domain/payment_exceptions.dart';
import 'package:prro/features/payment/domain/repositories/terminal_payment_service_i.dart'
    as terminal;
import 'package:prro/features/seller/domain/payment/payment_method_handler.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';

/// POS terminal payment (order-first).
///
/// `pay` is a no-op: the order must exist server-side before any money moves.
/// The backend creates `type=card` orders as `pending` (no cash/stock
/// movement), so the terminal charge and the `POST /orders/{id}/confirm` both
/// happen in [afterOrderCreated]. The charge never runs before the order
/// record exists, and confirm is re-call-safe, which keeps the flow
/// money-safe.
///
/// Card payments are disabled by the release flag in [PaymentConfig] until the
/// Phase 3 money-safety work ships; this handler is a defense-in-depth guard
/// behind `PayOrderUseCase`.
///
/// This handler is the **strict exception boundary**: every terminal-specific
/// exception is translated into one of the two app-level boundary types
/// ([PaymentException] for failures, [PaymentCancelledException] for cancels)
/// so callers never depend on terminal internals. A catch-all guarantees that
/// even an unexpected error becomes a [PaymentException] rather than leaking a
/// raw implementation exception past the boundary.
@injectable
class TerminalPaymentHandler implements PaymentMethodHandler {
  TerminalPaymentHandler(
    this._terminalPaymentService,
    this._ordersRepository,
    this._paymentConfig,
  );

  final terminal.TerminalPaymentServiceI _terminalPaymentService;
  final OrdersRepositoryI _ordersRepository;
  final PaymentConfig _paymentConfig;

  @override
  PaymentMethod get method => PaymentMethod.terminal;

  void _ensureEnabled() {
    if (_paymentConfig.terminalPaymentsEnabled) return;
    throw const PaymentException(
      PaymentConfig.terminalUnavailableMessage,
      reason: PaymentFailureReason.terminalEndpointUnavailable,
    );
  }

  @override
  Future<void> pay(PaymentRequest request) async => _ensureEnabled();

  @override
  Future<OrderReceipt> afterOrderCreated(
    OrderReceipt order,
    PaymentRequest request,
  ) async {
    _ensureEnabled();
    try {
      final result = await _terminalPaymentService.startPayment(
        CreatePaymentRequest(
          amount: request.amountKopecks,
          currency: request.currency,
          description: 'Order payment',
          orderId: order.orderId,
        ),
      );
      if (!result.success) {
        throw PaymentException(
          'Оплата не пройшла: ${result.status}',
          reason: PaymentFailureReason.verificationFailed,
        );
      }
    } on terminal.TerminalPaymentCancelledException {
      // Terminal/cashier cancellation stays a cancellation. Phase 1 keeps the
      // attempt pinned regardless of the callback — a post-launch non-success
      // outcome is `unknown` until the backend contract is agreed.
      throw const PaymentCancelledException();
    } on terminal.TerminalPaymentException catch (e, st) {
      // All well-defined terminal/callback/repository failures map to a single
      // boundary type, preserving the machine-readable reason and the original
      // cause + stack trace for diagnostics.
      throw PaymentException(
        e.message,
        reason: e.reason,
        cause: e,
        stackTrace: st,
      );
    } on PaymentException {
      // Already a boundary type (e.g. a translated failure from a deeper
      // layer); forward unchanged.
      rethrow;
    } on Object catch (e, st) {
      // Defense in depth: never let an unexpected error escape the boundary.
      throw PaymentException('Не вдалося оплатити.', cause: e, stackTrace: st);
    }

    // The charge succeeded → confirm the pending order so the backend
    // completes it (that is also when stock moves). A failed confirm is never
    // reported as a successful pending receipt: the order/charge outcome must
    // stay unresolved so the record survives and the cashier is told.
    final orderId = int.tryParse(order.orderId);
    if (orderId == null) {
      throw const PaymentException(
        'Не вдалося підтвердити оплату. Перевірте статус замовлення.',
        reason: PaymentFailureReason.verificationFailed,
      );
    }
    try {
      final confirmed = await _ordersRepository.confirmOrder(orderId);
      if (confirmed.status != 'completed') {
        throw const PaymentException(
          'Оплату не підтверджено. Перевірте статус замовлення.',
          reason: PaymentFailureReason.verificationFailed,
        );
      }
      return confirmed;
    } on PaymentException {
      rethrow;
    } on Object catch (e, st) {
      throw PaymentException(
        'Не вдалося підтвердити оплату. Перевірте статус замовлення.',
        reason: PaymentFailureReason.verificationFailed,
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  void cancel() => _terminalPaymentService.cancelPayment();
}
