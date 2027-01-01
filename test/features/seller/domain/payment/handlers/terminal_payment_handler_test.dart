import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prro/core/config/payment_config.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/features/payment/data/models/payment_request.dart';
import 'package:prro/features/payment/data/models/payment_result.dart';
import 'package:prro/features/payment/domain/payment_exceptions.dart';
import 'package:prro/features/payment/domain/repositories/terminal_payment_service_i.dart'
    as terminal;
import 'package:prro/features/seller/domain/payment/handlers/terminal_payment_handler.dart';
import 'package:prro/features/seller/domain/payment/payment_method_handler.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';
import 'package:talker/talker.dart';

class MockTerminalService extends Mock
    implements terminal.TerminalPaymentServiceI {}

class MockOrdersRepository extends Mock implements OrdersRepositoryI {}

OrderReceipt _receipt({String status = 'pending'}) => OrderReceipt(
  orderId: '42',
  lines: [],
  totalKopecks: 15000,
  tenderedKopecks: 15000,
  changeKopecks: 0,
  method: PaymentMethod.terminal,
  status: status,
  issuedAt: DateTime(2024),
  storeName: 'Store',
  cashierName: 'Cashier',
);

void main() {
  setUpAll(() {
    registerFallbackValue(
      const CreatePaymentRequest(amount: 0, currency: '', description: ''),
    );
  });

  late MockTerminalService service;
  late MockOrdersRepository ordersRepository;
  late TerminalPaymentHandler handler;
  late TerminalPaymentHandler disabledHandler;

  PaymentConfig config({required bool enabled}) => PaymentConfig(
    Talker(settings: TalkerSettings(useConsoleLogs: false)),
    terminalPaymentsEnabled: enabled,
  );

  setUp(() {
    service = MockTerminalService();
    ordersRepository = MockOrdersRepository();
    handler = TerminalPaymentHandler(
      service,
      ordersRepository,
      config(enabled: true),
    );
    disabledHandler = TerminalPaymentHandler(
      service,
      ordersRepository,
      config(enabled: false),
    );

    when(
      () => ordersRepository.confirmOrder(any()),
    ).thenAnswer((_) async => _receipt(status: 'completed'));
  });

  const request = PaymentRequest(
    amountKopecks: 15000,
    tenderedKopecks: 15000,
    currency: 'UAH',
  );

  test('method is terminal', () {
    expect(handler.method, PaymentMethod.terminal);
  });

  test(
    'pay is a no-op (order-first: nothing is charged before the order)',
    () async {
      await handler.pay(request);
      verifyNoMoreInteractions(service);
      verifyNoMoreInteractions(ordersRepository);
    },
  );

  group('release flag off', () {
    test('pay rejects before reaching the terminal service', () async {
      await expectLater(
        () => disabledHandler.pay(request),
        throwsA(
          isA<PaymentException>()
              .having(
                (e) => e.reason,
                'reason',
                PaymentFailureReason.terminalEndpointUnavailable,
              )
              .having(
                (e) => e.message,
                'message',
                PaymentConfig.terminalUnavailableMessage,
              ),
        ),
      );
      verifyNoMoreInteractions(service);
    });

    test('afterOrderCreated never starts a terminal payment', () async {
      await expectLater(
        () => disabledHandler.afterOrderCreated(_receipt(), request),
        throwsA(isA<PaymentException>()),
      );
      verifyNever(() => service.startPayment(any()));
      verifyNever(() => ordersRepository.confirmOrder(any()));
    });
  });

  group('afterOrderCreated', () {
    test(
      'maps order + request onto CreatePaymentRequest with order_id',
      () async {
        when(() => service.startPayment(any())).thenAnswer(
          (_) async => const PaymentResult(success: true, status: 'SUCCESS'),
        );

        await handler.afterOrderCreated(_receipt(), request);

        final captured =
            verify(() => service.startPayment(captureAny())).captured.single
                as CreatePaymentRequest;
        expect(captured.amount, 15000);
        expect(captured.currency, 'UAH');
        expect(captured.description, 'Order payment');
        expect(captured.orderId, '42');
      },
    );

    test('confirms the order after a successful charge and returns the '
        'confirmed receipt', () async {
      when(() => service.startPayment(any())).thenAnswer(
        (_) async => const PaymentResult(success: true, status: 'SUCCESS'),
      );

      final receipt = await handler.afterOrderCreated(_receipt(), request);

      verify(() => ordersRepository.confirmOrder(42)).called(1);
      expect(receipt.status, 'completed');
    });

    test('a confirm failure is never reported as success', () async {
      when(() => service.startPayment(any())).thenAnswer(
        (_) async => const PaymentResult(success: true, status: 'SUCCESS'),
      );
      when(
        () => ordersRepository.confirmOrder(any()),
      ).thenThrow(Exception('confirm 409'));

      await expectLater(
        () => handler.afterOrderCreated(_receipt(), request),
        throwsA(
          isA<PaymentException>().having(
            (e) => e.reason,
            'reason',
            PaymentFailureReason.verificationFailed,
          ),
        ),
      );
    });

    test('a confirm response that is not completed throws', () async {
      when(() => service.startPayment(any())).thenAnswer(
        (_) async => const PaymentResult(success: true, status: 'SUCCESS'),
      );
      when(
        () => ordersRepository.confirmOrder(any()),
      ).thenAnswer((_) async => _receipt());

      await expectLater(
        () => handler.afterOrderCreated(_receipt(), request),
        throwsA(isA<PaymentException>()),
      );
    });

    test(
      'a non-numeric order id is unresolved, not returned as success',
      () async {
        when(() => service.startPayment(any())).thenAnswer(
          (_) async => const PaymentResult(success: true, status: 'SUCCESS'),
        );

        final pending = OrderReceipt(
          orderId: 'abc-1',
          lines: [],
          totalKopecks: 15000,
          tenderedKopecks: 15000,
          changeKopecks: 0,
          method: PaymentMethod.terminal,
          status: 'pending',
          issuedAt: DateTime(2024),
          storeName: 'Store',
          cashierName: 'Cashier',
        );

        await expectLater(
          () => handler.afterOrderCreated(pending, request),
          throwsA(isA<PaymentException>()),
        );
        verifyNever(() => ordersRepository.confirmOrder(any()));
      },
    );

    test('charge failure means confirm is never called', () async {
      when(
        () => service.startPayment(any()),
      ).thenThrow(const terminal.PaymentTerminalFailureException('declined'));

      await expectLater(
        () => handler.afterOrderCreated(_receipt(), request),
        throwsA(isA<PaymentException>()),
      );
      verifyNever(() => ordersRepository.confirmOrder(any()));
    });

    test('result.success == false throws PaymentException', () async {
      when(() => service.startPayment(any())).thenAnswer(
        (_) async => const PaymentResult(success: false, status: 'FAILED'),
      );
      await expectLater(
        () => handler.afterOrderCreated(_receipt(), request),
        throwsA(
          isA<PaymentException>().having(
            (e) => e.message,
            'message',
            'Оплата не пройшла: FAILED',
          ),
        ),
      );
      verifyNever(() => ordersRepository.confirmOrder(any()));
    });
  });

  group('terminal exceptions map to PaymentException', () {
    Future<void> expectMapped(Object ex) async {
      when(() => service.startPayment(any())).thenThrow(ex);
      await expectLater(
        () => handler.afterOrderCreated(_receipt(), request),
        throwsA(
          isA<PaymentException>().having(
            (e) => e.message,
            'message',
            (ex as dynamic).message as String,
          ),
        ),
      );
    }

    test('TerminalLaunchFailedException', () async {
      await expectMapped(
        const terminal.TerminalLaunchFailedException('launch failed'),
      );
    });

    test('PaymentTerminalFailureException', () async {
      await expectMapped(
        const terminal.PaymentTerminalFailureException('terminal error'),
      );
    });

    test('PaymentCallbackTimeoutException', () async {
      await expectMapped(
        const terminal.PaymentCallbackTimeoutException('timed out'),
      );
    });

    test('InvalidCallbackException', () async {
      await expectMapped(
        const terminal.InvalidCallbackException('bad callback'),
      );
    });

    test('PaymentAlreadyInProgressException', () async {
      await expectMapped(
        const terminal.PaymentAlreadyInProgressException('in progress'),
      );
    });

    test(
      'TerminalPaymentEndpointUnavailableException keeps its reason and '
      'cause, so the seller sees an honest "card unavailable" outcome',
      () async {
        when(() => service.startPayment(any())).thenThrow(
          const terminal.TerminalPaymentEndpointUnavailableException(),
        );

        await expectLater(
          () => handler.afterOrderCreated(_receipt(), request),
          throwsA(
            isA<PaymentException>()
                .having(
                  (e) => e.reason,
                  'reason',
                  PaymentFailureReason.terminalEndpointUnavailable,
                )
                .having(
                  (e) => e.message,
                  'message',
                  contains('Оплата терміналом недоступна'),
                )
                .having(
                  (e) => e.cause,
                  'cause',
                  isA<terminal.TerminalPaymentEndpointUnavailableException>(),
                ),
          ),
        );
        verifyNever(() => ordersRepository.confirmOrder(any()));
      },
    );
  });

  test('terminal TerminalPaymentCancelledException maps to app '
      'PaymentCancelledException', () async {
    when(() => service.startPayment(any())).thenThrow(
      const terminal.TerminalPaymentCancelledException('cancelled at terminal'),
    );
    await expectLater(
      () => handler.afterOrderCreated(_receipt(), request),
      throwsA(isA<PaymentCancelledException>()),
    );
    verifyNever(() => ordersRepository.confirmOrder(any()));
  });

  test('cancel delegates to the service cancelPayment', () {
    when(() => service.cancelPayment()).thenReturn(null);
    handler.cancel();
    verify(() => service.cancelPayment()).called(1);
  });
}
