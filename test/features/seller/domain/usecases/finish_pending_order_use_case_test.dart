import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/domain/order_history.dart';
import 'package:prro/core/domain/repositories/order_history_repository_i.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/features/seller/domain/entities/payment_attempt.dart';
import 'package:prro/features/seller/domain/payment/pay_order_request.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';
import 'package:prro/features/seller/domain/repositories/payment_attempt_store_i.dart';
import 'package:prro/features/seller/domain/usecases/finish_pending_order_outcome.dart';
import 'package:prro/features/seller/domain/usecases/finish_pending_order_use_case.dart';
import 'package:prro/features/seller/domain/usecases/pay_order_use_case.dart';

class MockPaymentAttemptStore extends Mock implements PaymentAttemptStoreI {}

class MockOrderHistoryRepository extends Mock
    implements OrderHistoryRepositoryI {}

class MockOrdersRepository extends Mock implements OrdersRepositoryI {}

class MockPayOrderUseCase extends Mock implements PayOrderUseCase {}

OrderDetail _detail({
  int orderId = 1042,
  String status = 'pending',
  int totalKopecks = 45000,
}) => OrderDetail(
  orderId: orderId,
  shiftId: 7,
  status: status,
  createdAt: DateTime(2026, 1, 1, 12),
  totalKopecks: totalKopecks,
  items: const [],
  payment: OrderDetailPayment(
    method: PaymentMethod.terminal,
    tenderedKopecks: totalKopecks,
    changeKopecks: 0,
    totalKopecks: totalKopecks,
  ),
);

PaymentAttempt _attempt({
  String attemptId = 'attempt-1',
  String? orderId = '1042',
  String idempotencyKey = 'key-42',
  PaymentMethod method = PaymentMethod.terminal,
  int totalKopecks = 45000,
  int tenderedKopecks = 45000,
}) => PaymentAttempt(
  attemptId: attemptId,
  idempotencyKey: idempotencyKey,
  method: method,
  cartSnapshot: const [],
  totalKopecks: totalKopecks,
  tenderedKopecks: tenderedKopecks,
  ownerUsername: 'cashier',
  hadAmbiguousOutcome: true,
  status: PaymentAttemptStatus.unresolved,
  createdAt: DateTime(2026, 1, 1, 12),
  updatedAt: DateTime(2026, 1, 1, 12),
  orderId: orderId,
);

OrderReceipt _receipt({String status = 'completed'}) => OrderReceipt(
  orderId: '1042',
  lines: const [],
  totalKopecks: 45000,
  tenderedKopecks: 45000,
  changeKopecks: 0,
  method: PaymentMethod.terminal,
  status: status,
  issuedAt: DateTime(2026, 1, 1, 12),
  storeName: 'Store',
  cashierName: 'Cashier',
);

void main() {
  setUpAll(() {
    registerFallbackValue(
      const PayOrderRequest(
        attemptId: 'attempt',
        method: PaymentMethod.cash,
        tenderedKopecks: 0,
      ),
    );
  });

  late MockPaymentAttemptStore store;
  late MockOrderHistoryRepository history;
  late MockOrdersRepository orders;
  late MockPayOrderUseCase payOrder;
  late FinishPendingOrderUseCase useCase;

  setUp(() {
    store = MockPaymentAttemptStore();
    history = MockOrderHistoryRepository();
    orders = MockOrdersRepository();
    payOrder = MockPayOrderUseCase();
    useCase = FinishPendingOrderUseCase(
      attemptStore: store,
      orderHistoryRepository: history,
      ordersRepository: orders,
      payOrder: payOrder,
    );

    when(() => store.remove(any())).thenAnswer((_) async {});
  });

  group('load', () {
    test('nothing stored yields NoPendingOrder', () async {
      when(() => store.latestUnresolved()).thenReturn(null);

      expect(await useCase.load(), isA<NoPendingOrder>());
      verifyNever(() => history.getOrder(any()));
    });

    test(
      'a completed order is reported as settled and the record is dropped',
      () async {
        when(() => store.latestUnresolved()).thenReturn(_attempt());
        when(
          () => history.getOrder(1042),
        ).thenAnswer((_) async => _detail(status: 'completed'));

        final outcome = await useCase.load();

        expect(outcome, isA<PendingOrderAlreadySettled>());
        verify(() => store.remove('attempt-1')).called(1);
      },
    );

    test('a pending order is offered with the receipt total', () async {
      when(() => store.latestUnresolved()).thenReturn(_attempt());
      when(() => history.getOrder(1042)).thenAnswer((_) async => _detail());

      final outcome = await useCase.load();

      expect(
        outcome,
        isA<PendingOrderUnfinished>()
            .having((o) => o.attemptId, 'attemptId', 'attempt-1')
            .having((o) => o.orderId, 'orderId', '1042')
            .having((o) => o.totalKopecks, 'totalKopecks', 45000)
            .having((o) => o.idempotencyKey, 'idempotencyKey', 'key-42'),
      );
    });

    test(
      'an unreadable receipt still offers the order, using snapshot total',
      () async {
        when(
          () => store.latestUnresolved(),
        ).thenReturn(_attempt(totalKopecks: 44000));
        when(() => history.getOrder(1042)).thenThrow(
          const ApiException(
            'Не знайдено.',
            code: 'not_found',
            statusCode: 404,
          ),
        );

        final outcome = await useCase.load();

        expect(outcome, isA<PendingOrderUnfinished>());
        final unfinished = outcome as PendingOrderUnfinished;
        expect(unfinished.orderId, '1042');
        expect(unfinished.totalKopecks, 44000);
        verifyNever(() => store.remove(any()));
      },
    );

    test(
      'a cash attempt without an order id is offered by attempt id',
      () async {
        when(() => store.latestUnresolved()).thenReturn(
          _attempt(
            orderId: null,
            method: PaymentMethod.cash,
            totalKopecks: 44000,
          ),
        );

        final outcome = await useCase.load();

        expect(
          outcome,
          isA<PendingOrderUnfinished>()
              .having((o) => o.orderId, 'orderId', 'attempt-1')
              .having((o) => o.method, 'method', PaymentMethod.cash)
              .having((o) => o.totalKopecks, 'totalKopecks', 44000),
        );
        verifyNever(() => history.getOrder(any()));
      },
    );
  });

  group('confirm', () {
    test('a successful confirm clears the matching record', () async {
      when(() => orders.confirmOrder(1042)).thenAnswer((_) async => _receipt());

      final outcome = await useCase.confirm(_attempt());

      expect(outcome, isA<PendingOrderConfirmed>());
      verify(() => store.remove('attempt-1')).called(1);
    });

    test('a 404 means the shift is closed and clears the record', () async {
      when(() => orders.confirmOrder(1042)).thenThrow(
        const ApiException('Не знайдено.', code: 'not_found', statusCode: 404),
      );

      final outcome = await useCase.confirm(_attempt());

      expect(outcome, isA<PendingOrderShiftClosed>());
      verify(() => store.remove('attempt-1')).called(1);
    });

    test('any other failure keeps the record so a retry is possible', () async {
      when(
        () => orders.confirmOrder(1042),
      ).thenThrow(const ApiException('Помилка сервера.', statusCode: 500));

      final outcome = await useCase.confirm(_attempt());

      expect(outcome, isA<PendingOrderConfirmFailed>());
      verifyNever(() => store.remove(any()));
    });

    test('a transport failure keeps the record too', () async {
      when(() => orders.confirmOrder(1042)).thenThrow(StateError('offline'));

      final outcome = await useCase.confirm(_attempt());

      expect(outcome, isA<PendingOrderConfirmFailed>());
      verifyNever(() => store.remove(any()));
    });

    test(
      'an order id that is not a server-side id is kept, not retried',
      () async {
        final outcome = await useCase.confirm(
          _attempt(orderId: 'not-a-number'),
        );

        expect(outcome, isA<PendingOrderConfirmFailed>());
        verifyNever(() => store.remove(any()));
        verifyNever(() => orders.confirmOrder(any()));
      },
    );

    test('confirm uses the stored id, parsed as a server-side id', () async {
      when(() => orders.confirmOrder(1042)).thenAnswer((_) async => _receipt());

      await useCase.confirm(_attempt());

      verify(() => orders.confirmOrder(1042)).called(1);
    });

    test(
      'a pinned cash attempt is retried with the same key/attempt',
      () async {
        final cashAttempt = _attempt(
          orderId: null,
          method: PaymentMethod.cash,
          tenderedKopecks: 50000,
        );
        when(() => payOrder(any())).thenAnswer((_) async => _receipt());

        final outcome = await useCase.confirm(cashAttempt);

        expect(outcome, isA<PendingOrderConfirmed>());
        final request =
            verify(() => payOrder(captureAny())).captured.single
                as PayOrderRequest;
        expect(request.attemptId, cashAttempt.attemptId);
        expect(request.method, PaymentMethod.cash);
        expect(request.tenderedKopecks, 50000);
        verifyNever(() => orders.confirmOrder(any()));
      },
    );
  });

  group('reject', () {
    test('drops only the matching local record', () async {
      await useCase.reject('attempt-1');

      verify(() => store.remove('attempt-1')).called(1);
      verifyNever(() => orders.confirmOrder(any()));
      verifyNever(() => history.getOrder(any()));
    });

    test('uses the latest unresolved attempt when no id is given', () async {
      when(() => store.latestUnresolved()).thenReturn(_attempt());

      await useCase.reject();

      verify(() => store.remove('attempt-1')).called(1);
    });
  });
}
