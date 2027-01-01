import 'package:injectable/injectable.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/domain/order_history.dart';
import 'package:prro/core/domain/repositories/order_history_repository_i.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/features/payment/domain/payment_exceptions.dart';
import 'package:prro/features/seller/domain/entities/payment_attempt.dart';
import 'package:prro/features/seller/domain/payment/pay_order_request.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';
import 'package:prro/features/seller/domain/repositories/payment_attempt_store_i.dart';
import 'package:prro/features/seller/domain/usecases/finish_pending_order_outcome.dart';
import 'package:prro/features/seller/domain/usecases/pay_order_use_case.dart';

/// Resolves the payment attempt a previous session left pinned.
///
/// The design is forced by what the backend actually offers: only `completed`
/// orders are listed, `POST /orders/{id}/confirm` 404s once the order's shift
/// is closed, there is no cancel/void route, and nothing can tell the client
/// whether money moved. The only handle is the attempt record the client wrote
/// itself.
///
/// Consequences that are deliberate, not oversights:
///
/// * No re-charge is ever attempted for a card order. Only a confirm
///   (idempotent, safe to repeat) is offered.
/// * For a pinned cash attempt (no order id) the resolution is an idempotent
///   retry of `placeOrder` with the same key and parked snapshot.
/// * Rejecting only clears the local record. The server-side order stays
///   `pending` and unfindable until a cancel/void route exists (B7); the seller
///   is told that in the confirmation.
///
/// All wording lives here, at the boundary that already owns the words the
/// seller reads.
@injectable
class FinishPendingOrderUseCase {
  FinishPendingOrderUseCase({
    required this._attemptStore,
    required this._orderHistoryRepository,
    required this._ordersRepository,
    required this._payOrder,
  });

  final PaymentAttemptStoreI _attemptStore;
  final OrderHistoryRepositoryI _orderHistoryRepository;
  final OrdersRepositoryI _ordersRepository;
  final PayOrderUseCase _payOrder;

  /// Reads the latest pinned attempt and resolves what the server thinks of
  /// it.
  ///
  /// [PendingOrderAlreadySettled] is the case where the interrupted flow did
  /// finish before the process died, so the record is stale and dropped.
  Future<FinishPendingOrderOutcome> load() {
    final pending = _attemptStore.latestUnresolved();
    if (pending == null) return Future.value(const NoPendingOrder());

    return _unfinishedFrom(pending);
  }

  Future<FinishPendingOrderOutcome> _unfinishedFrom(
    PaymentAttempt pending,
  ) async {
    final attemptTotal = pending.totalKopecks > 0 ? pending.totalKopecks : null;
    final orderId = pending.orderId;
    if (orderId == null || orderId.isEmpty) {
      return PendingOrderUnfinished(
        attemptId: pending.attemptId,
        orderId: pending.attemptId,
        idempotencyKey: pending.idempotencyKey,
        method: pending.method,
        createdAt: pending.createdAt,
        totalKopecks: attemptTotal,
      );
    }

    final numericId = int.tryParse(orderId);
    if (numericId == null) {
      return PendingOrderUnfinished(
        attemptId: pending.attemptId,
        orderId: orderId,
        idempotencyKey: pending.idempotencyKey,
        method: pending.method,
        createdAt: pending.createdAt,
        totalKopecks: attemptTotal,
      );
    }

    final OrderDetail detail;
    try {
      detail = await _orderHistoryRepository.getOrder(numericId);
    } on Object {
      // The receipt is unreadable (offline, server error, an order the history
      // route no longer serves). The order is still unfinished, so offer the
      // actions with the amount unknown rather than pretending it is settled.
      return PendingOrderUnfinished(
        attemptId: pending.attemptId,
        orderId: orderId,
        idempotencyKey: pending.idempotencyKey,
        method: pending.method,
        createdAt: pending.createdAt,
        totalKopecks: attemptTotal,
      );
    }

    if (detail.status == 'completed') {
      await _attemptStore.remove(pending.attemptId);
      return const PendingOrderAlreadySettled('Оплату вже підтверджено.');
    }

    return PendingOrderUnfinished(
      attemptId: pending.attemptId,
      orderId: orderId,
      idempotencyKey: pending.idempotencyKey,
      method: pending.method,
      createdAt: pending.createdAt,
      totalKopecks: detail.totalKopecks,
    );
  }

  /// Resolves [pending]: confirms a card order (safe to repeat), or retries an
  /// idempotent placement for a pinned cash/unknown-order attempt.
  Future<FinishPendingOrderOutcome> confirm(PaymentAttempt pending) {
    if (pending.method == PaymentMethod.terminal &&
        pending.orderId != null &&
        pending.orderId!.isNotEmpty) {
      return _confirmOrder(pending);
    }
    return _retryPlacement(pending);
  }

  Future<FinishPendingOrderOutcome> _confirmOrder(
    PaymentAttempt pending,
  ) async {
    final orderId = int.tryParse(pending.orderId ?? '');
    if (orderId == null) {
      // Not a server-side id we could confirm; keep the record rather than
      // silently dropping an unresolved sale.
      return const PendingOrderConfirmFailed(
        'Не вдалося підтвердити оплату. Спробувати ще раз?',
      );
    }

    try {
      final receipt = await _ordersRepository.confirmOrder(orderId);
      if (receipt.status != 'completed') {
        return const PendingOrderConfirmFailed(
          'Оплату не підтверджено. Перевірте статус замовлення.',
        );
      }
      await _attemptStore.remove(pending.attemptId);
      return const PendingOrderConfirmed('Оплату підтверджено.');
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        await _attemptStore.remove(pending.attemptId);
        return const PendingOrderShiftClosed(
          'Зміну закрито — зверніться до менеджера.',
        );
      }
      return const PendingOrderConfirmFailed(
        'Не вдалося підтвердити оплату. Спробувати ще раз?',
      );
    } on Object {
      return const PendingOrderConfirmFailed(
        'Не вдалося підтвердити оплату. Спробувати ще раз?',
      );
    }
  }

  Future<FinishPendingOrderOutcome> _retryPlacement(
    PaymentAttempt pending,
  ) async {
    try {
      final receipt = await _payOrder(
        PayOrderRequest(
          attemptId: pending.attemptId,
          method: pending.method,
          tenderedKopecks: pending.tenderedKopecks,
        ),
      );
      if (receipt.status == 'completed') {
        return const PendingOrderConfirmed('Оплату підтверджено.');
      }
      return const PendingOrderConfirmFailed(
        'Оплату не підтверджено. Перевірте статус замовлення.',
      );
    } on PaymentCancelledException {
      return const PendingOrderConfirmFailed(
        'Оплату не підтверджено. Перевірте статус замовлення.',
      );
    } on PaymentException catch (e) {
      if (_attemptStore.read(pending.attemptId) == null) {
        return PendingOrderReleased(e.message);
      }
      return PendingOrderConfirmFailed(e.message);
    } on Object {
      if (_attemptStore.read(pending.attemptId) == null) {
        return const PendingOrderReleased('Спробу закрито, кошик відновлено.');
      }
      return const PendingOrderConfirmFailed(
        'Не вдалося підтвердити оплату. Спробувати ще раз?',
      );
    }
  }

  /// Rejects the pinned attempt: the local record is dropped and nothing else
  /// happens. The server-side order stays `pending` and unfindable (B7), which
  /// the caller must say before calling.
  Future<void> reject([String? attemptId]) async {
    final id = attemptId ?? _attemptStore.latestUnresolved()?.attemptId;
    if (id == null) return;
    await _attemptStore.remove(id);
  }
}
