import 'package:prro/features/seller/domain/entities/payment_attempt.dart';

/// Thrown when a caller tries to change a pinned attempt's key, method or
/// parked cart snapshot.
class PaymentAttemptLockedException implements Exception {
  const PaymentAttemptLockedException(this.message);

  final String message;

  @override
  String toString() => 'PaymentAttemptLockedException: $message';
}

/// Persistence for payment attempts (drafts and unresolved/pinned sales).
///
/// Attempts are stored as a list keyed by `attemptId`, each stamped with its
/// owner. Reads are synchronous (SharedPreferences is synchronous) and only
/// return attempts visible to the current owner; writes are asynchronous and
/// preserve other attempts and other owners.
abstract interface class PaymentAttemptStoreI {
  /// Creates or updates [attempt] without overwriting other attempts.
  ///
  /// Stamps the owner from the current session when the attempt does not carry
  /// one. Throws [PaymentAttemptLockedException] if an existing pinned attempt
  /// would have its key, method, total or cart snapshot changed.
  Future<void> save(PaymentAttempt attempt);

  /// The attempt with [attemptId], or `null` when missing/not owned by the
  /// current session.
  PaymentAttempt? read(String attemptId);

  /// All attempts visible to the current owner, oldest first.
  List<PaymentAttempt> list();

  /// The most recent draft attempt for the current owner, if any.
  PaymentAttempt? latestDraft();

  /// Unresolved/pinned attempts for the current owner, oldest first.
  List<PaymentAttempt> unresolvedAttempts();

  /// The most recent unresolved/pinned attempt, if any.
  PaymentAttempt? latestUnresolved();

  /// Removes only the matching attempt. Safe when nothing matches.
  Future<void> remove(String attemptId);

  /// Removes all attempts visible to the current owner. Safe when empty.
  Future<void> clear();
}
