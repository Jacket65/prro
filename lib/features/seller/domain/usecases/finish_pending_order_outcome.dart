import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:prro/core/domain/order.dart';

part 'finish_pending_order_outcome.freezed.dart';

/// What FinishPendingOrderUseCase found or did about a pinned attempt.
///
/// A sealed union rather than a status enum so each case carries exactly what
/// the resume UI needs, and so an exhaustive `switch` over the result cannot
/// silently forget a case.
sealed class FinishPendingOrderOutcome {
  const FinishPendingOrderOutcome();
}

/// Nothing is pending — there is no attempt to finish or to say anything about.
@Freezed(toJson: false)
class NoPendingOrder extends FinishPendingOrderOutcome with _$NoPendingOrder {
  const NoPendingOrder();
}

/// The stored order is already `completed` server-side: the record was dropped,
/// because the charge and the confirm both landed before the app died.
@Freezed(toJson: false)
class PendingOrderAlreadySettled extends FinishPendingOrderOutcome
    with _$PendingOrderAlreadySettled {
  const PendingOrderAlreadySettled(this.message);

  /// Wording owned here, at the boundary the rest of the app already treats as
  /// the single source of words (see PayOrderUseCase).
  final String message;
}

/// A pinned attempt the seller can finish/retry or reject.
///
/// [orderId] is the server-side order id when one exists, otherwise the
/// attempt id used as a display handle. [totalKopecks] is `null` when the
/// receipt could not be read and no snapshot total exists — the banner must
/// not invent one.
@Freezed(toJson: false)
class PendingOrderUnfinished extends FinishPendingOrderOutcome
    with _$PendingOrderUnfinished {
  const PendingOrderUnfinished({
    required this.attemptId,
    required this.orderId,
    required this.idempotencyKey,
    required this.method,
    required this.createdAt,
    this.totalKopecks,
  });

  final String attemptId;
  final String orderId;

  /// The key the attempt was placed with; kept identical on any retry so the
  /// backend resolves it to the same order instead of a new one.
  final String idempotencyKey;

  final PaymentMethod method;
  final DateTime createdAt;

  final int? totalKopecks;
}

/// `POST /orders/{id}/confirm` (or an idempotent placement retry) succeeded:
/// the attempt record was cleared.
@Freezed(toJson: false)
class PendingOrderConfirmed extends FinishPendingOrderOutcome
    with _$PendingOrderConfirmed {
  const PendingOrderConfirmed(this.message);

  final String message;
}

/// Confirm answered 404 — the order's shift is closed, so nothing further can
/// be confirmed.
@Freezed(toJson: false)
class PendingOrderShiftClosed extends FinishPendingOrderOutcome
    with _$PendingOrderShiftClosed {
  const PendingOrderShiftClosed(this.message);

  final String message;
}

/// The pinned attempt was released (definite no-order/no-charge outcome) and
/// its cart snapshot restored; the record is gone.
@Freezed(toJson: false)
class PendingOrderReleased extends FinishPendingOrderOutcome
    with _$PendingOrderReleased {
  const PendingOrderReleased(this.message);

  final String message;
}

/// Confirm/retry failed for any other reason. The record is **kept**, so the
/// seller can retry; nothing is claimed about the charge either way.
@Freezed(toJson: false)
class PendingOrderConfirmFailed extends FinishPendingOrderOutcome
    with _$PendingOrderConfirmFailed {
  const PendingOrderConfirmFailed(this.message);

  final String message;
}
