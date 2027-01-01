import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/domain/order.dart';

part 'payment_attempt.freezed.dart';

/// Lifecycle of a persisted payment attempt (one logical sale).
///
/// * [draft] — the key/method is reserved for the active cart while the
///   payment dialog is open; the cart is still editable and no order has been
///   placed. A draft is safe to release/restore.
/// * [placing] — the attempt was persisted and the active cart was parked
///   immediately before `POST /orders`; the outcome may be unknown.
/// * [orderCreated] — the server returned an order record, but a terminal
///   charge/confirm has not settled yet.
/// * [unresolved] — the attempt is pinned: an order or charge may exist and
///   must not be duplicated or edited until resolved.
enum PaymentAttemptStatus { draft, placing, orderCreated, unresolved }

/// One persisted sale attempt.
///
/// Owns the idempotency key, the chosen method and the parked cart snapshot.
/// Everything except [status], [orderId], [terminalSessionId],
/// [hadAmbiguousOutcome] and timestamps is immutable once the attempt leaves
/// [PaymentAttemptStatus.draft] — enforced by `PaymentAttemptStoreI.save`.
@Freezed(toJson: false)
abstract class PaymentAttempt with _$PaymentAttempt {
  const factory PaymentAttempt({
    required String attemptId,
    required String idempotencyKey,
    required PaymentMethod method,
    required List<Product> cartSnapshot,
    required int totalKopecks,
    required int tenderedKopecks,
    required String ownerUsername,
    required bool hadAmbiguousOutcome,
    required PaymentAttemptStatus status,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? orderId,
    String? terminalSessionId,
  }) = _PaymentAttempt;
}

extension PaymentAttemptX on PaymentAttempt {
  /// A draft still belongs to the editable active cart; every other attempt is
  /// pinned and its snapshot/key/method must not change.
  bool get isLocked =>
      status != PaymentAttemptStatus.draft || hadAmbiguousOutcome;
}
