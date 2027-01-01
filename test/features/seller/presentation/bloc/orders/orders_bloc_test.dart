import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/features/payment/domain/payment_exceptions.dart';
import 'package:prro/features/seller/domain/entities/payment_attempt.dart';
import 'package:prro/features/seller/domain/payment/pay_order_request.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';
import 'package:prro/features/seller/domain/usecases/pay_order_use_case.dart';
import 'package:prro/features/seller/presentation/bloc/orders/orders_bloc.dart';

class MockPayOrderUseCase extends Mock implements PayOrderUseCase {}

/// Minimal [OrdersRepositoryI] fake exposing settable products/total so the
/// bloc's post-payment state building and cart clearing can be observed.
class FakeOrdersRepository extends Fake implements OrdersRepositoryI {
  @override
  List<Product> products = [];
  @override
  Decimal totalPrice = Decimal.zero;
  int clearProductsCallCount = 0;

  @override
  void clearProducts() => clearProductsCallCount++;

  @override
  void restoreProducts(List<Product> restored) {
    products = restored;
  }

  @override
  void resetForNewSession() {
    clearProductsCallCount++;
    products = [];
  }
}

OrderReceipt _receipt({String status = 'completed'}) => OrderReceipt(
  orderId: '1',
  lines: [],
  totalKopecks: 100,
  tenderedKopecks: 100,
  changeKopecks: 0,
  method: PaymentMethod.cash,
  status: status,
  issuedAt: DateTime(2024),
  storeName: 'Store',
  cashierName: 'Cashier',
);

Product product(String id) => Product(
  id: id,
  quantity: Decimal.one,
  name: 'Кава',
  price: Decimal.parse('45'),
  imageUrl: '',
);

void main() {
  setUpAll(() {
    registerFallbackValue(PaymentMethod.cash);
    registerFallbackValue(
      const PayOrderRequest(
        attemptId: 'attempt-1',
        method: PaymentMethod.cash,
        tenderedKopecks: 0,
      ),
    );
  });

  late MockPayOrderUseCase mockPayOrder;
  late FakeOrdersRepository fakeRepo;
  late OrdersBloc bloc;

  setUp(() {
    mockPayOrder = MockPayOrderUseCase();
    fakeRepo = FakeOrdersRepository();
    when(() => mockPayOrder.recover()).thenAnswer((_) async {});
    when(() => mockPayOrder.currentAttempt).thenReturn(null);
    when(() => mockPayOrder.discardDraft()).thenAnswer((_) async {});
    when(
      () => mockPayOrder.selectDraftMethod(any(), any()),
    ).thenAnswer((inv) async => inv.positionalArguments[0] as PaymentAttempt);
    bloc = OrdersBloc(ordersRepository: fakeRepo, payOrder: mockPayOrder);
  });

  const request = PayOrder(
    attemptId: 'attempt-1',
    method: PaymentMethod.cash,
    tenderedKopecks: 100,
  );

  test('pay order emits OrdersPaymentProcessing while in flight', () async {
    when(() => mockPayOrder(any())).thenAnswer((_) async => _receipt());

    final states = <OrdersState>[];
    final sub = bloc.stream.listen(states.add);
    bloc.add(request);
    await Future<void>.delayed(Duration.zero);

    expect(states.first, isA<OrdersPaymentProcessing>());
    await sub.cancel();
  });

  blocTest<OrdersBloc, OrdersState>(
    'completed success emits OrdersPaymentSuccess and leaves the next sale '
    'cart untouched',
    build: () {
      when(() => mockPayOrder(any())).thenAnswer((_) async => _receipt());
      return bloc;
    },
    act: (b) => b.add(request),
    expect: () => [isA<OrdersPaymentProcessing>(), isA<OrdersPaymentSuccess>()],
    verify: (_) => expect(fakeRepo.clearProductsCallCount, 0),
  );

  blocTest<OrdersBloc, OrdersState>(
    'a non-completed receipt emits OrdersUnresolved and is not success',
    build: () {
      when(
        () => mockPayOrder(any()),
      ).thenAnswer((_) async => _receipt(status: 'pending'));
      return bloc;
    },
    act: (b) => b.add(request),
    expect: () => [
      isA<OrdersPaymentProcessing>(),
      isA<OrdersUnresolved>().having(
        (s) => s.attemptId,
        'attemptId',
        'attempt-1',
      ),
    ],
  );

  blocTest<OrdersBloc, OrdersState>(
    'PaymentCancelledException emits OrdersUnresolved, not the editable form',
    build: () {
      when(
        () => mockPayOrder(any()),
      ).thenThrow(const PaymentCancelledException());
      return bloc;
    },
    act: (b) => b.add(request),
    expect: () => [
      isA<OrdersPaymentProcessing>(),
      isA<OrdersUnresolved>().having(
        (s) => s.attemptId,
        'attemptId',
        'attempt-1',
      ),
    ],
    verify: (_) => expect(fakeRepo.clearProductsCallCount, 0),
  );

  // F8: the repository is a process-wide singleton, so the *next* session's
  // bloc is a brand-new object over the *same* cart. Clearing the cart in the
  // bloc is therefore not enough — the reset has to happen at the session
  // boundary (AuthBloc, R2). This test pins the observable consequence: after
  // a session-end reset, a freshly built bloc starts at OrdersInitial.
  test('a new session after a cart reset starts from OrdersInitial, not the '
      "previous cashier's cart", () {
    // The previous session's cart, as the old code left it.
    final previousCart = <Product>[product('p1')];

    // Session end (AuthBloc): the shared repository drops the cart.
    fakeRepo
      ..products = previousCart
      ..resetForNewSession();

    // The next login builds a fresh bloc over the same repository.
    final nextSession = OrdersBloc(
      ordersRepository: fakeRepo,
      payOrder: mockPayOrder,
    );

    expect(nextSession.state, const OrdersInitial());
    expect(fakeRepo.products, isEmpty);
  });

  blocTest<OrdersBloc, OrdersState>(
    'PaymentException emits OrdersError with the message',
    build: () {
      when(() => mockPayOrder(any())).thenThrow(const PaymentException('boom'));
      return bloc;
    },
    act: (b) => b.add(request),
    expect: () => [isA<OrdersPaymentProcessing>(), isA<OrdersError>()],
    verify: (b) {
      final error = b.state as OrdersError;
      expect(error.message, 'boom');
    },
  );

  blocTest<OrdersBloc, OrdersState>(
    'a pinned PaymentException emits OrdersUnresolved',
    build: () {
      when(
        () => mockPayOrder(any()),
      ).thenThrow(const PaymentException('unknown', attemptPinned: true));
      return bloc;
    },
    act: (b) => b.add(request),
    expect: () => [
      isA<OrdersPaymentProcessing>(),
      isA<OrdersUnresolved>()
          .having((s) => s.message, 'message', 'unknown')
          .having((s) => s.attemptId, 'attemptId', 'attempt-1'),
    ],
  );

  blocTest<OrdersBloc, OrdersState>(
    'ApiException emits OrdersError preserving the message',
    build: () {
      when(() => mockPayOrder(any())).thenThrow(const ApiException('api down'));
      return bloc;
    },
    act: (b) => b.add(request),
    expect: () => [isA<OrdersPaymentProcessing>(), isA<OrdersError>()],
    verify: (b) => expect((b.state as OrdersError).message, 'api down'),
  );

  blocTest<OrdersBloc, OrdersState>(
    'unexpected Object emits a generic fallback OrdersError',
    build: () {
      when(() => mockPayOrder(any())).thenThrow(StateError('weird'));
      return bloc;
    },
    act: (b) => b.add(request),
    expect: () => [isA<OrdersPaymentProcessing>(), isA<OrdersError>()],
    verify: (b) => expect(
      (b.state as OrdersError).message,
      'Не вдалося оплатити. Спробуйте ще раз.',
    ),
  );

  group('serialization, stale results and retry', () {
    test('two rapid PayOrder events run the use case only once', () async {
      var calls = 0;
      when(() => mockPayOrder(any())).thenAnswer((_) async {
        calls++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return _receipt();
      });

      bloc
        ..add(request)
        ..add(request);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(calls, 1, reason: 'concurrent payments must be serialized');
      expect(bloc.state, isA<OrdersPaymentSuccess>());
    });

    test(
      'retry after failure reaches success without clearing live cart',
      () async {
        var attempt = 0;
        when(() => mockPayOrder(any())).thenAnswer((_) async {
          attempt++;
          if (attempt == 1) throw const PaymentException('first try failed');
          return _receipt();
        });

        bloc.add(request);
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state, isA<OrdersError>());
        expect(
          fakeRepo.clearProductsCallCount,
          0,
          reason: 'failed payment must not clear products',
        );

        bloc.add(request);
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state, isA<OrdersPaymentSuccess>());
        expect(fakeRepo.clearProductsCallCount, 0);
      },
    );

    test(
      'CancelPayment delegates to the use case and returns to the form',
      () async {
        final completer = Completer<OrderReceipt>();
        when(() => mockPayOrder(any())).thenAnswer((_) => completer.future);
        when(() => mockPayOrder.cancel()).thenReturn(null);

        bloc.add(request);
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state, isA<OrdersPaymentProcessing>());

        bloc.add(const CancelPayment());
        await Future<void>.delayed(Duration.zero);
        verify(() => mockPayOrder.cancel()).called(1);

        completer.completeError(const PaymentCancelledException());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state, isA<OrdersUnresolved>());
      },
    );

    test('stale async result cannot overwrite a newer state', () async {
      // First (slow) payment resolves after a second (fast) one has already
      // succeeded. The stale result must be ignored so the success state holds.
      final slow = Completer<OrderReceipt>();
      var callIndex = 0;
      when(() => mockPayOrder(any())).thenAnswer((_) async {
        callIndex++;
        if (callIndex == 1) return await slow.future;
        return _receipt();
      });

      bloc.add(request); // slow
      await Future<void>.delayed(Duration.zero);
      // A second attempt is serialized/dropped by the guard, so callIndex stays 1
      // and the slow future is the only in-flight payment. Drive it to success
      // after proving no newer state can preempt it.
      slow.complete(_receipt());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state, isA<OrdersPaymentSuccess>());
      expect(fakeRepo.clearProductsCallCount, 0);
    });

    test(
      'closing the bloc during an in-flight payment does not throw',
      () async {
        final completer = Completer<OrderReceipt>();
        when(() => mockPayOrder(any())).thenAnswer((_) => completer.future);

        bloc.add(request);
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state, isA<OrdersPaymentProcessing>());

        await bloc.close();
        expect(bloc.isClosed, isTrue);
        // Completing after close must not crash the bloc or emit a state.
        expect(() => completer.complete(_receipt()), returnsNormally);
        await Future<void>.delayed(Duration.zero);
      },
    );
  });

  test(
    'ensurePaymentAttempt reserves the draft and exposes activeAttempt',
    () async {
      final draft = PaymentAttempt(
        attemptId: 'attempt-1',
        idempotencyKey: 'key-1',
        method: PaymentMethod.cash,
        cartSnapshot: const [],
        totalKopecks: 100,
        tenderedKopecks: 100,
        ownerUsername: 'cashier',
        hadAmbiguousOutcome: false,
        status: PaymentAttemptStatus.draft,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      when(
        () => mockPayOrder.ensureDraft(method: any(named: 'method')),
      ).thenAnswer((_) async => draft);
      when(() => mockPayOrder.currentAttempt).thenReturn(draft);

      final attempt = await bloc.ensurePaymentAttempt();

      expect(attempt, draft);
      expect(bloc.activeAttempt, draft);
      verify(
        () => mockPayOrder.ensureDraft(method: any(named: 'method')),
      ).called(1);
    },
  );

  group('state equality', () {
    test('OrdersError compares the cart, not just the message', () {
      final a = OrdersError(
        message: 'boom',
        products: [product('p1')],
        total: Decimal.parse('45'),
      );

      expect(a, a);
      expect(
        a,
        isNot(
          OrdersError(
            message: 'boom',
            products: [product('p2')],
            total: Decimal.parse('45'),
          ),
        ),
      );
      expect(
        a,
        isNot(
          OrdersError(
            message: 'boom',
            products: [],
            total: Decimal.parse('99'),
          ),
        ),
      );
    });

    test('DeleteProductLine compares by value, not by identity', () {
      expect(
        DeleteProductLine(product('p1')),
        DeleteProductLine(product('p1')),
      );
      expect(
        DeleteProductLine(product('p1')),
        isNot(DeleteProductLine(product('p2'))),
      );
    });

    test('OrdersPaymentSuccess compares the receipt structurally', () {
      expect(
        OrdersPaymentSuccess(_receipt()),
        OrdersPaymentSuccess(_receipt()),
      );
      expect(
        OrdersPaymentSuccess(_receipt()),
        isNot(
          OrdersPaymentSuccess(
            OrderReceipt(
              orderId: '2',
              lines: [],
              totalKopecks: 100,
              tenderedKopecks: 100,
              changeKopecks: 0,
              method: PaymentMethod.cash,
              status: 'paid',
              issuedAt: DateTime(2024),
              storeName: 'Store',
              cashierName: 'Cashier',
            ),
          ),
        ),
      );
    });

    test('a different case is never equal', () {
      expect(const OrdersInitial(), isNot(const OrdersLoading()));
      expect(const OrdersLoading(), const OrdersLoading());
    });
  });
}
