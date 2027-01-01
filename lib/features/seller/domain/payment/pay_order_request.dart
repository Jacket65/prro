import 'package:prro/core/domain/order.dart';

/// UI → application request to pay for a payment attempt.
///
/// The idempotency key, method and cart snapshot are owned by the persisted
/// attempt, not the dialog; the request only names the attempt and carries the
/// cashier's tendered amount for this click.
final class PayOrderRequest {
  const PayOrderRequest({
    required this.attemptId,
    required this.method,
    required this.tenderedKopecks,
  });

  /// The persisted attempt (draft or pinned) this payment belongs to.
  final String attemptId;

  /// The method the cashier selected in the dialog. For a pinned attempt this
  /// must match the attempt's method; switching while the outcome is unknown
  /// is rejected.
  final PaymentMethod method;

  final int tenderedKopecks;
}
