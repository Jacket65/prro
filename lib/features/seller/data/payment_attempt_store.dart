import 'dart:async';
import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:injectable/injectable.dart';
import 'package:prro/core/domain/bean.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/domain/drink_option.dart';
import 'package:prro/core/domain/measure_unit.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/utils/json.dart';
import 'package:prro/features/seller/domain/entities/payment_attempt.dart';
import 'package:prro/features/seller/domain/repositories/payment_attempt_store_i.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences-backed [PaymentAttemptStoreI].
///
/// All attempts live under one JSON key as a list keyed by `attemptId`; a save
/// is a single `setString` so a crash cannot leave a half-written record. The
/// legacy single-pending-order keys are migrated once on construction.
///
/// Not an environment-scoped binding: records are ordinary app state (not
/// credentials), and SharedPreferences is registered in both environments so
/// the mock app resumes an interrupted sale exactly like production.
@LazySingleton(as: PaymentAttemptStoreI)
class PaymentAttemptStore implements PaymentAttemptStoreI {
  PaymentAttemptStore(this._prefs) {
    _attempts.addAll(_decode(_prefs.getString(_keyAttempts)));
    _migrateLegacy();
  }

  final SharedPreferences _prefs;
  final List<PaymentAttempt> _attempts = [];

  static const _keyAttempts = 'payment_attempts_v1';

  // Legacy single-slot pending-order keys (pre-attempt-store).
  static const _keyLegacyOrderId = 'pending_order_id';
  static const _keyLegacyIdempotencyKey = 'pending_order_idempotency_key';
  static const _keyLegacyCreatedAt = 'pending_order_created_at';
  static const _keyLegacyUsername = 'pending_order_username';

  static const List<String> _legacyKeys = [
    _keyLegacyOrderId,
    _keyLegacyIdempotencyKey,
    _keyLegacyCreatedAt,
    _keyLegacyUsername,
  ];

  static const _keySessionUsername = 'username';

  Future<void> _writeQueue = Future<void>.value();
  Future<void> _legacyCleanup = Future<void>.value();

  /// Completes once any legacy-key migration write/cleanup has been queued.
  Future<void> get migrationComplete => _legacyCleanup;

  String get _sessionUsername => _prefs.getString(_keySessionUsername) ?? '';

  bool _visible(PaymentAttempt attempt) {
    final session = _sessionUsername;
    // A record saved with no session at all stays readable when no session is
    // active; once a session exists it must match so another seller's record
    // is never offered or operated on.
    return session.isEmpty || attempt.ownerUsername == session;
  }

  @override
  Future<void> save(PaymentAttempt attempt) async {
    await _legacyCleanup;
    final index = _attempts.indexWhere((a) => a.attemptId == attempt.attemptId);
    final existing = index == -1 ? null : _attempts[index];
    final owner = attempt.ownerUsername.isNotEmpty
        ? attempt.ownerUsername
        : existing?.ownerUsername.isNotEmpty == true
        ? existing!.ownerUsername
        : _sessionUsername;
    final stamped = attempt.ownerUsername == owner
        ? attempt
        : attempt.copyWith(ownerUsername: owner);

    if (existing != null && existing.isLocked) {
      final changed =
          existing.idempotencyKey != stamped.idempotencyKey ||
          existing.method != stamped.method ||
          existing.totalKopecks != stamped.totalKopecks ||
          existing.tenderedKopecks != stamped.tenderedKopecks ||
          existing.ownerUsername != stamped.ownerUsername ||
          !_sameProducts(existing.cartSnapshot, stamped.cartSnapshot);
      if (changed) {
        throw const PaymentAttemptLockedException(
          'Заблоковану спробу оплати не можна змінювати.',
        );
      }
    }

    if (index == -1) {
      _attempts.add(stamped);
    } else {
      _attempts[index] = stamped;
    }
    await _persist();
  }

  @override
  PaymentAttempt? read(String attemptId) {
    for (final attempt in _attempts) {
      if (attempt.attemptId == attemptId) {
        return _visible(attempt) ? attempt : null;
      }
    }
    return null;
  }

  @override
  List<PaymentAttempt> list() {
    final visible = _attempts.where(_visible).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List.unmodifiable(visible);
  }

  @override
  PaymentAttempt? latestDraft() {
    for (final attempt in list().reversed) {
      if (attempt.status == PaymentAttemptStatus.draft) return attempt;
    }
    return null;
  }

  @override
  List<PaymentAttempt> unresolvedAttempts() {
    return List.unmodifiable(
      list().where(
        (a) =>
            a.status == PaymentAttemptStatus.placing ||
            a.status == PaymentAttemptStatus.orderCreated ||
            a.status == PaymentAttemptStatus.unresolved,
      ),
    );
  }

  @override
  PaymentAttempt? latestUnresolved() {
    final unresolved = unresolvedAttempts();
    return unresolved.isEmpty ? null : unresolved.last;
  }

  @override
  Future<void> remove(String attemptId) async {
    await _legacyCleanup;
    final index = _attempts.indexWhere(
      (a) => a.attemptId == attemptId && _visible(a),
    );
    if (index == -1) return;
    _attempts.removeAt(index);
    await _persist();
  }

  @override
  Future<void> clear() async {
    await _legacyCleanup;
    _attempts.removeWhere(_visible);
    await _persist();
  }

  Future<void> _persist() {
    final payload = jsonEncode(_attempts.map(_attemptToJson).toList());
    final next = _writeQueue.then((_) async {
      await _prefs.setString(_keyAttempts, payload);
    });
    // Keep the queue alive even if one write fails; the caller still receives
    // the error through [next].
    _writeQueue = next.catchError((Object _) {});
    return next;
  }

  void _migrateLegacy() {
    final hasLegacy = _legacyKeys.any(_prefs.containsKey);
    if (!hasLegacy) return;

    final orderId = _prefs.getString(_keyLegacyOrderId);
    final idempotencyKey = _prefs.getString(_keyLegacyIdempotencyKey);
    if (orderId != null &&
        orderId.isNotEmpty &&
        idempotencyKey != null &&
        idempotencyKey.isNotEmpty) {
      final alreadyMigrated = _attempts.any(
        (a) => a.orderId == orderId && a.idempotencyKey == idempotencyKey,
      );
      if (!alreadyMigrated) {
        final username = _prefs.getString(_keyLegacyUsername) ?? '';
        final createdAt =
            DateTime.tryParse(_prefs.getString(_keyLegacyCreatedAt) ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        _attempts.add(
          PaymentAttempt(
            attemptId: 'legacy-$orderId',
            idempotencyKey: idempotencyKey,
            method: PaymentMethod.terminal,
            cartSnapshot: const [],
            totalKopecks: 0,
            tenderedKopecks: 0,
            ownerUsername: username,
            hadAmbiguousOutcome: true,
            status: PaymentAttemptStatus.unresolved,
            createdAt: createdAt,
            updatedAt: createdAt,
            orderId: orderId,
          ),
        );
      }
    }

    _legacyCleanup = Future.wait<void>([
      for (final key in _legacyKeys) _prefs.remove(key).then((_) {}),
      _persist(),
    ]).then((_) {});
  }

  List<PaymentAttempt> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final attempts = <PaymentAttempt>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final attempt = _attemptFromJson(entry.cast<String, dynamic>());
        if (attempt != null) attempts.add(attempt);
      }
      return attempts;
    } on Object {
      return const [];
    }
  }

  Map<String, dynamic> _attemptToJson(PaymentAttempt a) => {
    'attempt_id': a.attemptId,
    'idempotency_key': a.idempotencyKey,
    'method': a.method.name,
    'cart': a.cartSnapshot.map(_productToJson).toList(),
    'total_kopecks': a.totalKopecks,
    'tendered_kopecks': a.tenderedKopecks,
    'owner_username': a.ownerUsername,
    'had_ambiguous_outcome': a.hadAmbiguousOutcome,
    'status': a.status.name,
    'created_at': a.createdAt.toIso8601String(),
    'updated_at': a.updatedAt.toIso8601String(),
    if (a.orderId != null) 'order_id': a.orderId,
    if (a.terminalSessionId != null) 'terminal_session_id': a.terminalSessionId,
  };

  PaymentAttempt? _attemptFromJson(Map<String, dynamic> json) {
    final attemptId = stringOrEmpty(json['attempt_id']);
    final idempotencyKey = stringOrEmpty(json['idempotency_key']);
    if (attemptId.isEmpty || idempotencyKey.isEmpty) return null;
    final cart = <Product>[];
    final rawCart = json['cart'];
    if (rawCart is List) {
      for (final line in rawCart) {
        if (line is! Map) continue;
        cart.add(_productFromJson(line.cast<String, dynamic>()));
      }
    }
    final now = DateTime.now();
    final createdAt =
        DateTime.tryParse(stringOrEmpty(json['created_at'])) ?? now;
    final updatedAt =
        DateTime.tryParse(stringOrEmpty(json['updated_at'])) ?? createdAt;
    return PaymentAttempt(
      attemptId: attemptId,
      idempotencyKey: idempotencyKey,
      method: _parseMethod(json['method']),
      cartSnapshot: List.unmodifiable(cart),
      totalKopecks: parseInt(json['total_kopecks']),
      tenderedKopecks: parseInt(json['tendered_kopecks']),
      ownerUsername: stringOrEmpty(json['owner_username']),
      hadAmbiguousOutcome: boolOrFalse(json['had_ambiguous_outcome']),
      status: _parseStatus(json['status']),
      createdAt: createdAt,
      updatedAt: updatedAt,
      orderId: stringOrNull(json['order_id']),
      terminalSessionId: stringOrNull(json['terminal_session_id']),
    );
  }

  PaymentMethod _parseMethod(Object? raw) {
    final name = stringOrEmpty(raw);
    for (final method in PaymentMethod.values) {
      if (method.name == name) return method;
    }
    return PaymentMethod.cash;
  }

  PaymentAttemptStatus _parseStatus(Object? raw) {
    final name = stringOrEmpty(raw);
    for (final status in PaymentAttemptStatus.values) {
      if (status.name == name) return status;
    }
    return PaymentAttemptStatus.unresolved;
  }

  Map<String, dynamic> _productToJson(Product p) => {
    'id': p.id,
    'name': p.name,
    'quantity': p.quantity.toString(),
    'price': p.price.toString(),
    'image_url': p.imageUrl,
    if (p.unit != null) 'unit': _unitToJson(p.unit!),
    'selected_options': p.selectedOptions.map(_optionToJson).toList(),
    if (p.selectedBean != null) 'selected_bean': _beanToJson(p.selectedBean!),
  };

  Product _productFromJson(Map<String, dynamic> json) {
    final unitRaw = json['unit'];
    final options = <SelectedOption>[];
    final rawOptions = json['selected_options'];
    if (rawOptions is List) {
      for (final entry in rawOptions) {
        if (entry is Map) {
          options.add(_optionFromJson(entry.cast<String, dynamic>()));
        }
      }
    }
    final beanRaw = json['selected_bean'];
    return Product(
      id: stringOrEmpty(json['id']),
      name: stringOrEmpty(json['name']),
      quantity: parseDecimal(json['quantity'], fallback: Decimal.one),
      price: parseDecimal(json['price']),
      imageUrl: stringOrEmpty(json['image_url']),
      unit: unitRaw is Map
          ? _unitFromJson(unitRaw.cast<String, dynamic>())
          : null,
      selectedOptions: List.unmodifiable(options),
      selectedBean: beanRaw is Map
          ? _beanFromJson(beanRaw.cast<String, dynamic>())
          : null,
    );
  }

  Map<String, dynamic> _unitToJson(MeasureUnit u) => {
    'id': u.id,
    'name': u.name,
    'step': u.step.toString(),
    'scale': u.scale,
  };

  MeasureUnit _unitFromJson(Map<String, dynamic> json) => MeasureUnit(
    id: parseInt(json['id']),
    name: stringOrEmpty(json['name']),
    step: parseDecimal(json['step'], fallback: Decimal.one),
    scale: parseInt(json['scale']),
  );

  Map<String, dynamic> _optionToJson(SelectedOption o) => {
    'option_id': o.optionId,
    'name': o.name,
    'price_delta': o.priceDelta.toString(),
    'quantity': o.quantity,
  };

  SelectedOption _optionFromJson(Map<String, dynamic> json) => SelectedOption(
    optionId: parseInt(json['option_id']),
    name: stringOrEmpty(json['name']),
    priceDelta: parseDecimal(json['price_delta']),
    quantity: parseInt(json['quantity'], fallback: 1),
  );

  Map<String, dynamic> _beanToJson(Bean b) => {'id': b.id, 'name': b.name};

  Bean _beanFromJson(Map<String, dynamic> json) =>
      Bean(id: parseInt(json['id']), name: stringOrEmpty(json['name']));

  bool _sameProducts(List<Product> a, List<Product> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
