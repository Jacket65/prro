import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:prro/features/seller/domain/repositories/payment_attempt_store_i.dart';
import 'package:prro/features/seller/domain/usecases/finish_pending_order_outcome.dart';
import 'package:prro/features/seller/domain/usecases/finish_pending_order_use_case.dart';
import 'package:prro/features/seller/presentation/bloc/pending_order/finish_pending_order_state.dart';

/// Drives the resume banner for a payment attempt a previous session left
/// pinned/unfinished.
///
/// A single instance is owned by `SellerScreen`, not by the banner widget: the
/// banner has to be visible in two scopes (the check column while a shift is
/// open, and the open-shift gate when it is not) and two instances would run
/// the same resolution twice.
class PendingOrderCubit extends Cubit<PendingOrderState> {
  PendingOrderCubit(this._finishPendingOrder, this._pendingOrderStore)
    : super(const PendingOrderHidden());

  final FinishPendingOrderUseCase _finishPendingOrder;
  final PaymentAttemptStoreI _pendingOrderStore;

  /// What [load] learned about the pinned attempt.
  ///
  /// Kept so a failed confirm can put the banner back exactly as it was.
  PendingOrderUnfinished? _unfinished;

  /// Resolves what the stored record refers to. Call once on screen entry and
  /// whenever a payment attempt becomes unresolved.
  Future<void> load() async {
    final pending = _pendingOrderStore.latestUnresolved();
    if (pending == null) {
      _unfinished = null;
      emit(const PendingOrderHidden());
      return;
    }

    emit(const PendingOrderResolving());
    final outcome = await _finishPendingOrder.load();
    if (isClosed) return;

    switch (outcome) {
      case NoPendingOrder():
        _unfinished = null;
        emit(const PendingOrderHidden());
      case PendingOrderAlreadySettled(:final message):
        _unfinished = null;
        emit(PendingOrderNotice(message));
      case PendingOrderUnfinished(
        :final totalKopecks,
        :final attemptId,
        :final orderId,
        :final method,
      ):
        _unfinished = outcome;
        emit(
          PendingOrderReady(
            attemptId: attemptId,
            orderId: orderId,
            method: method,
            totalKopecks: totalKopecks,
            createdAt: pending.createdAt,
          ),
        );
      // Confirm outcomes are produced only by confirm(); load never sees them.
      case PendingOrderConfirmed() ||
          PendingOrderShiftClosed() ||
          PendingOrderReleased() ||
          PendingOrderConfirmFailed():
        break;
    }
  }

  /// Confirms/retries the pinned attempt. The record is only cleared by the
  /// use case when the answer is final, so a failure keeps the entry and the
  /// actions that retry it.
  Future<void> confirm() async {
    final pending = _pendingOrderStore.latestUnresolved();
    if (pending == null) return;
    if (state is PendingOrderResolving) return;

    emit(const PendingOrderResolving());
    final outcome = await _finishPendingOrder.confirm(pending);
    if (isClosed) return;

    switch (outcome) {
      case PendingOrderConfirmed(:final message) ||
          PendingOrderShiftClosed(:final message) ||
          PendingOrderReleased(:final message):
        _unfinished = null;
        emit(PendingOrderNotice(message));
      case PendingOrderConfirmFailed(:final message):
        // The record survives, so the banner and its actions come back.
        final unfinished = _unfinished;
        emit(
          PendingOrderReady(
            attemptId: unfinished?.attemptId ?? pending.attemptId,
            orderId:
                unfinished?.orderId ?? pending.orderId ?? pending.attemptId,
            method: unfinished?.method ?? pending.method,
            createdAt: pending.createdAt,
            totalKopecks: unfinished?.totalKopecks,
            message: message,
          ),
        );
      // load() is the only producer of the remaining three.
      case NoPendingOrder() ||
          PendingOrderAlreadySettled() ||
          PendingOrderUnfinished():
        break;
    }
  }

  /// Rejects the pinned attempt locally. The server-side order stays pending
  /// and unfindable — the caller asks the seller about that first.
  Future<void> reject() async {
    final id = _unfinished?.attemptId;
    await _finishPendingOrder.reject(id);
    if (isClosed) return;
    _unfinished = null;
    emit(const PendingOrderHidden());
  }

  /// Dismisses a notice that has been read.
  void dismissNotice() {
    _unfinished = null;
    emit(const PendingOrderHidden());
  }
}
