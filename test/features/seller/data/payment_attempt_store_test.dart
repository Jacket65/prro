import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prro/core/domain/bean.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/domain/drink_option.dart';
import 'package:prro/core/domain/measure_unit.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/features/seller/data/payment_attempt_store.dart';
import 'package:prro/features/seller/domain/entities/payment_attempt.dart';
import 'package:prro/features/seller/domain/repositories/payment_attempt_store_i.dart';
import 'package:shared_preferences/shared_preferences.dart';

PaymentAttempt attempt({
  String attemptId = 'attempt-1',
  String key = 'key-1',
  PaymentMethod method = PaymentMethod.cash,
  List<Product> snapshot = const [],
  int totalKopecks = 4500,
  int tenderedKopecks = 5000,
  String owner = '',
  bool ambiguous = false,
  PaymentAttemptStatus status = PaymentAttemptStatus.draft,
  String? orderId,
  DateTime? createdAt,
}) {
  final ts = createdAt ?? DateTime(2026, 1, 1, 10);
  return PaymentAttempt(
    attemptId: attemptId,
    idempotencyKey: key,
    method: method,
    cartSnapshot: snapshot,
    totalKopecks: totalKopecks,
    tenderedKopecks: tenderedKopecks,
    ownerUsername: owner,
    hadAmbiguousOutcome: ambiguous,
    status: status,
    createdAt: ts,
    updatedAt: ts,
    orderId: orderId,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late PaymentAttemptStore store;

  Future<void> reset([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    prefs = await SharedPreferences.getInstance();
    store = PaymentAttemptStore(prefs);
  }

  setUp(() async {
    await reset();
  });

  group('PaymentAttemptStore', () {
    test('read/latest are null with nothing saved', () {
      expect(store.read('missing'), isNull);
      expect(store.list(), isEmpty);
      expect(store.latestDraft(), isNull);
      expect(store.latestUnresolved(), isNull);
    });

    test('save then read round-trips the whole attempt', () async {
      await store.save(
        attempt(orderId: '1042', status: PaymentAttemptStatus.unresolved),
      );

      final saved = store.read('attempt-1');

      expect(saved, isNotNull);
      expect(saved!.orderId, '1042');
      expect(saved.idempotencyKey, 'key-1');
      expect(saved.method, PaymentMethod.cash);
      expect(saved.totalKopecks, 4500);
      expect(saved.tenderedKopecks, 5000);
      expect(saved.createdAt, DateTime(2026, 1, 1, 10));
    });

    test(
      'round-trips the exact cart snapshot with options, bean and unit',
      () async {
        final product = Product(
          id: '42',
          name: 'Лате',
          price: Decimal.parse('45.25'),
          imageUrl: 'https://example.test/latte.png',
          quantity: Decimal.parse('1.5'),
          unit: MeasureUnit(
            id: 2,
            name: 'мл',
            step: Decimal.parse('0.01'),
            scale: 2,
          ),
          selectedOptions: [
            SelectedOption(
              optionId: 7,
              name: 'Соєве молоко',
              priceDelta: Decimal.parse('12.50'),
              quantity: 2,
            ),
          ],
          selectedBean: const Bean(id: 3, name: 'Ефіопія Сидамо'),
        );
        final saved = attempt(
          snapshot: [product],
          status: PaymentAttemptStatus.unresolved,
        );
        await store.save(saved);

        // New store instance = app restart: decode from the single JSON key.
        final restarted = PaymentAttemptStore(
          await SharedPreferences.getInstance(),
        );
        final read = restarted.read(saved.attemptId)!;

        expect(read.cartSnapshot, hasLength(1));
        final line = read.cartSnapshot.single;
        expect(line.id, '42');
        expect(line.name, 'Лате');
        expect(line.price, Decimal.parse('45.25'));
        expect(line.quantity, Decimal.parse('1.5'));
        expect(line.unit?.name, 'мл');
        expect(line.selectedOptions.single.name, 'Соєве молоко');
        expect(line.selectedOptions.single.priceDelta, Decimal.parse('12.50'));
        expect(line.selectedBean?.name, 'Ефіопія Сидамо');
      },
    );

    test(
      'save is keyed by attempt id and never overwrites another attempt',
      () async {
        await store.save(attempt(attemptId: 'a', key: 'ka'));
        await store.save(attempt(attemptId: 'b', key: 'kb'));

        expect(store.list().map((a) => a.attemptId), ['a', 'b']);
        expect(store.read('a')?.idempotencyKey, 'ka');
        expect(store.read('b')?.idempotencyKey, 'kb');
      },
    );

    test(
      'a pinned attempt rejects changes to key/method/snapshot/total',
      () async {
        final product = Product(
          id: '1',
          name: 'Еспресо',
          price: Decimal.parse('35'),
          imageUrl: '',
          quantity: Decimal.one,
        );
        await store.save(
          attempt(
            snapshot: [product],
            status: PaymentAttemptStatus.unresolved,
            ambiguous: true,
          ),
        );

        final pinned = store.read('attempt-1')!;

        expect(
          () => store.save(pinned.copyWith(idempotencyKey: 'new-key')),
          throwsA(isA<PaymentAttemptLockedException>()),
        );
        expect(
          () => store.save(pinned.copyWith(method: PaymentMethod.terminal)),
          throwsA(isA<PaymentAttemptLockedException>()),
        );
        expect(
          () => store.save(pinned.copyWith(totalKopecks: 1)),
          throwsA(isA<PaymentAttemptLockedException>()),
        );
        expect(
          () => store.save(
            pinned.copyWith(
              cartSnapshot: [product.copyWith(quantity: Decimal.parse('2'))],
            ),
          ),
          throwsA(isA<PaymentAttemptLockedException>()),
        );
      },
    );

    test(
      'a pinned attempt still allows status/order/ambiguity updates',
      () async {
        await store.save(
          attempt(status: PaymentAttemptStatus.placing, ambiguous: true),
        );
        final pinned = store.read('attempt-1')!;

        await store.save(
          pinned.copyWith(
            status: PaymentAttemptStatus.orderCreated,
            orderId: '77',
            updatedAt: DateTime(2026, 1, 2),
          ),
        );

        final updated = store.read('attempt-1')!;
        expect(updated.status, PaymentAttemptStatus.orderCreated);
        expect(updated.orderId, '77');
        expect(updated.hadAmbiguousOutcome, isTrue);
      },
    );

    test('unresolvedAttempts excludes drafts and keeps order', () async {
      await store.save(attempt(attemptId: 'draft', createdAt: DateTime(2026)));
      await store.save(
        attempt(
          attemptId: 'pinned',
          status: PaymentAttemptStatus.unresolved,
          ambiguous: true,
          createdAt: DateTime(2026, 1, 2),
        ),
      );
      await store.save(
        attempt(
          attemptId: 'placing',
          status: PaymentAttemptStatus.placing,
          ambiguous: true,
          createdAt: DateTime(2026, 1, 3),
        ),
      );

      expect(store.latestDraft()?.attemptId, 'draft');
      expect(store.unresolvedAttempts().map((a) => a.attemptId), [
        'pinned',
        'placing',
      ]);
      expect(store.latestUnresolved()?.attemptId, 'placing');
    });

    test('remove drops only the matching attempt', () async {
      await store.save(attempt(attemptId: 'a', key: 'ka'));
      await store.save(attempt(attemptId: 'b', key: 'kb'));

      await store.remove('a');

      expect(store.read('a'), isNull);
      expect(store.read('b'), isNotNull);
    });

    test('remove is safe when nothing matches', () async {
      await store.remove('missing');
      expect(store.list(), isEmpty);
    });

    test('clear drops the visible attempts', () async {
      await store.save(attempt(attemptId: 'a', key: 'ka'));

      await store.clear();

      expect(store.list(), isEmpty);
    });

    test('clear is safe with nothing saved', () async {
      await store.clear();
      expect(store.list(), isEmpty);
    });

    test('a torn legacy write is not offered as resumable', () async {
      await reset({'pending_order_id': '1042'});

      expect(store.latestUnresolved(), isNull);
      await store.migrationComplete;
      expect(prefs.getString('pending_order_id'), isNull);
    });

    test('legacy single-pending-order keys migrate into an attempt', () async {
      final created = DateTime.utc(2026, 1, 1, 12);
      await reset({
        'username': 'cashier',
        'pending_order_id': '1042',
        'pending_order_idempotency_key': 'key-42',
        'pending_order_created_at': created.toIso8601String(),
        'pending_order_username': 'cashier',
      });

      final migrated = store.latestUnresolved();

      expect(migrated, isNotNull);
      expect(migrated!.attemptId, 'legacy-1042');
      expect(migrated.orderId, '1042');
      expect(migrated.idempotencyKey, 'key-42');
      expect(migrated.method, PaymentMethod.terminal);
      expect(migrated.ownerUsername, 'cashier');
      expect(migrated.status, PaymentAttemptStatus.unresolved);
      expect(migrated.hadAmbiguousOutcome, isTrue);
      expect(migrated.createdAt, created);

      await store.migrationComplete;
      expect(prefs.getString('pending_order_id'), isNull);
      expect(prefs.getString('pending_order_idempotency_key'), isNull);
      expect(prefs.getString('pending_order_username'), isNull);
      expect(prefs.getString('pending_order_created_at'), isNull);

      // Survives a restart from the new key.
      final restarted = PaymentAttemptStore(
        await SharedPreferences.getInstance(),
      );
      expect(restarted.latestUnresolved()?.orderId, '1042');
    });

    test('corrupt attempt JSON is ignored instead of crashing', () async {
      await reset({'payment_attempts_v1': '{not-json'});

      expect(store.list(), isEmpty);
    });
  });

  group('session ownership', () {
    Future<PaymentAttemptStore> storeFor(String sessionUsername) async {
      await reset({'username': sessionUsername});
      return store;
    }

    test('the attempt is stamped with the seller who wrote it', () async {
      final store = await storeFor('cashier');
      await store.save(attempt());

      expect(store.read('attempt-1')?.ownerUsername, 'cashier');
    });

    test('a re-login by the same seller keeps the attempt', () async {
      final store = await storeFor('cashier');
      await store.save(
        attempt(status: PaymentAttemptStatus.unresolved, ambiguous: true),
      );

      expect(store.latestUnresolved()?.attemptId, 'attempt-1');
    });

    test("a different seller's attempt is hidden, not offered", () async {
      final cashier = await storeFor('cashier');
      await cashier.save(
        attempt(status: PaymentAttemptStatus.unresolved, ambiguous: true),
      );

      await prefs.setString('username', 'manager');
      final asManager = PaymentAttemptStore(prefs);

      expect(asManager.read('attempt-1'), isNull);
      expect(asManager.list(), isEmpty);
      expect(asManager.latestUnresolved(), isNull);
    });

    test('saving does not overwrite another owner attempt', () async {
      await prefs.setString('username', 'cashier');
      await store.save(
        attempt(
          attemptId: 'cashier-attempt',
          status: PaymentAttemptStatus.unresolved,
          ambiguous: true,
        ),
      );

      await prefs.setString('username', 'manager');
      await store.save(
        attempt(
          attemptId: 'manager-attempt',
          status: PaymentAttemptStatus.unresolved,
          ambiguous: true,
        ),
      );

      expect(store.list().map((a) => a.attemptId), ['manager-attempt']);

      await prefs.setString('username', 'cashier');
      expect(store.list().map((a) => a.attemptId), ['cashier-attempt']);
      expect(store.read('manager-attempt'), isNull);
    });

    test('a legacy record owned by another seller is hidden', () async {
      await reset({
        'username': 'manager',
        'pending_order_id': '1042',
        'pending_order_idempotency_key': 'key-42',
        'pending_order_username': 'cashier',
      });

      expect(store.latestUnresolved(), isNull);
    });

    test('a record written with no session at all still reads back', () async {
      await reset();
      await store.save(attempt());

      expect(store.read('attempt-1')?.attemptId, 'attempt-1');
      expect(store.read('attempt-1')?.ownerUsername, '');
    });

    test('clear drops the ownership stamp too', () async {
      final store = await storeFor('cashier');
      await store.save(attempt());

      await store.clear();

      final raw = await SharedPreferences.getInstance();
      expect(raw.getString('payment_attempts_v1'), '[]');
    });
  });
}
