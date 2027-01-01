import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prro/core/config/payment_config.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/features/payment/domain/payment_exceptions.dart';
import 'package:prro/features/seller/data/payment_attempt_store.dart';
import 'package:prro/features/seller/domain/entities/payment_attempt.dart';
import 'package:prro/features/seller/domain/payment/handlers/cash_payment_handler.dart';
import 'package:prro/features/seller/domain/payment/handlers/terminal_payment_handler.dart';
import 'package:prro/features/seller/domain/payment/pay_order_request.dart';
import 'package:prro/features/seller/domain/payment/payment_method_handler.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';
import 'package:prro/features/seller/domain/repositories/payment_attempt_store_i.dart';
import 'package:prro/features/seller/domain/usecases/pay_order_use_case.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talker/talker.dart';

class MockCashHandler extends Mock implements CashPaymentHandler {}

class MockTerminalHandler extends Mock implements TerminalPaymentHandler {}

class MockOrdersRepository extends Mock implements OrdersRepositoryI {}

Product _product({
  String id = '1',
  String name = 'Еспресо',
  String price = '50',
  String quantity = '1',
}) => Product(
  id: id,
  name: name,
  price: Decimal.parse(price),
  imageUrl: '',
  quantity: Decimal.parse(quantity),
);

OrderReceipt _receipt({
  String orderId = '1',
  String status = 'completed',
  PaymentMethod method = PaymentMethod.cash,
  int totalKopecks = 5000,
  int tenderedKopecks = 6000,
}) => OrderReceipt(
  orderId: orderId,
  lines: const [],
  totalKopecks: totalKopecks,
  tenderedKopecks: tenderedKopecks,
  changeKopecks: tenderedKopecks - totalKopecks,
  method: method,
  status: status,
  issuedAt: DateTime(2024),
  storeName: 'Store',
  cashierName: 'Cashier',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(PaymentMethod.cash);
    registerFallbackValue(<Product>[]);
    registerFallbackValue(
      const PaymentRequest(
        amountKopecks: 0,
        tenderedKopecks: 0,
        currency: 'UAH',
      ),
    );
    registerFallbackValue(_receipt());
    registerFallbackValue(
      const PayOrderRequest(
        attemptId: 'attempt',
        method: PaymentMethod.cash,
        tenderedKopecks: 0,
      ),
    );
  });

  late SharedPreferences prefs;
  late PaymentAttemptStore store;
  late MockCashHandler cash;
  late MockTerminalHandler terminal;
  late MockOrdersRepository repo;
  late List<Product> cart;
  late PayOrderUseCase useCase;
  late PayOrderUseCase disabledUseCase;

  PayOrderUseCase buildUseCase({required bool terminalEnabled}) {
    return PayOrderUseCase(
      ordersRepository: repo,
      attemptStore: store,
      cash: cash,
      terminal: terminal,
      paymentConfig: PaymentConfig(
        Talker(settings: TalkerSettings(useConsoleLogs: false)),
        terminalPaymentsEnabled: terminalEnabled,
      ),
    );
  }

  void stubPlaceOrder(
    Future<OrderReceipt> Function({
      required String idempotencyKey,
      required List<Product> lines,
      required PaymentMethod method,
      required int tenderedKopecks,
    })
    handler,
  ) {
    when(
      () => repo.placeOrder(
        method: any(named: 'method'),
        tenderedKopecks: any(named: 'tenderedKopecks'),
        idempotencyKey: any(named: 'idempotencyKey'),
        lines: any(named: 'lines'),
      ),
    ).thenAnswer(
      (inv) => handler(
        idempotencyKey: inv.namedArguments[#idempotencyKey] as String,
        lines: inv.namedArguments[#lines] as List<Product>,
        method: inv.namedArguments[#method] as PaymentMethod,
        tenderedKopecks: inv.namedArguments[#tenderedKopecks] as int,
      ),
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({'username': 'cashier'});
    prefs = await SharedPreferences.getInstance();
    store = PaymentAttemptStore(prefs);
    cart = [_product()];

    cash = MockCashHandler();
    terminal = MockTerminalHandler();
    repo = MockOrdersRepository();

    when(() => repo.products).thenAnswer((_) => List.unmodifiable(cart));
    when(() => repo.totalPrice).thenReturn(Decimal.parse('50'));
    when(() => repo.clearProducts()).thenAnswer((_) => cart = []);
    when(() => repo.restoreProducts(any())).thenAnswer((inv) {
      cart = List.of(inv.positionalArguments[0] as List<Product>);
    });
    stubPlaceOrder(({
      required idempotencyKey,
      required lines,
      required method,
      required tenderedKopecks,
    }) async {
      return _receipt(
        method: method,
        status: method == PaymentMethod.terminal ? 'pending' : 'completed',
      );
    });
    when(() => cash.method).thenReturn(PaymentMethod.cash);
    when(() => terminal.method).thenReturn(PaymentMethod.terminal);
    when(() => cash.pay(any())).thenAnswer((_) async {});
    when(() => terminal.pay(any())).thenAnswer((_) async {});
    when(() => cash.cancel()).thenReturn(null);
    when(() => terminal.cancel()).thenReturn(null);
    when(
      () => cash.afterOrderCreated(any(), any()),
    ).thenAnswer((inv) async => inv.positionalArguments[0] as OrderReceipt);
    when(
      () => terminal.afterOrderCreated(any(), any()),
    ).thenAnswer((_) async => _receipt(method: PaymentMethod.terminal));

    useCase = buildUseCase(terminalEnabled: true);
    disabledUseCase = buildUseCase(terminalEnabled: false);
  });

  Future<PayOrderRequest> prepare(
    PayOrderUseCase uc, {
    PaymentMethod method = PaymentMethod.cash,
    int tenderedKopecks = 6000,
  }) async {
    final draft = await uc.ensureDraft(method: method);
    return PayOrderRequest(
      attemptId: draft.attemptId,
      method: method,
      tenderedKopecks: tenderedKopecks,
    );
  }

  group('draft attempt', () {
    test('ensureDraft persists a key and cart snapshot', () async {
      final draft = await useCase.ensureDraft();

      expect(draft.idempotencyKey, isNotEmpty);
      expect(draft.attemptId, isNotEmpty);
      expect(draft.cartSnapshot, cart);
      expect(draft.totalKopecks, 5000);
      expect(draft.status, PaymentAttemptStatus.draft);
      expect(cart, isNotEmpty, reason: 'draft does not park the cart yet');
      expect(store.read(draft.attemptId)?.idempotencyKey, draft.idempotencyKey);
    });

    test('reopening the dialog reuses the same attempt and key', () async {
      final first = await useCase.ensureDraft();
      final second = await useCase.ensureDraft();

      expect(second.attemptId, first.attemptId);
      expect(second.idempotencyKey, first.idempotencyKey);
      expect(store.list(), hasLength(1));
    });

    test(
      'the draft method can change before payment and the key stays',
      () async {
        final draft = await useCase.ensureDraft();
        final terminalDraft = await useCase.selectDraftMethod(
          draft.attemptId,
          PaymentMethod.terminal,
        );

        expect(terminalDraft.method, PaymentMethod.terminal);
        expect(terminalDraft.idempotencyKey, draft.idempotencyKey);
      },
    );

    test(
      'discardDraft drops the draft when the active cart is emptied',
      () async {
        await useCase.ensureDraft();

        await useCase.discardDraft();

        expect(store.list(), isEmpty);
      },
    );
  });

  group('handler selection', () {
    test('cash request uses the cash handler only', () async {
      final request = await prepare(useCase);

      await useCase(request);

      verify(() => cash.pay(any())).called(1);
      verifyNever(() => terminal.pay(any()));
    });

    test('terminal request uses the terminal handler only', () async {
      final request = await prepare(useCase, method: PaymentMethod.terminal);

      await useCase(request);

      verify(() => terminal.pay(any())).called(1);
      verifyNever(() => cash.pay(any()));
    });

    test(
      'terminal is rejected before parking when the release flag is off',
      () async {
        final draft = await disabledUseCase.ensureDraft(
          method: PaymentMethod.terminal,
        );

        await expectLater(
          () => disabledUseCase(
            PayOrderRequest(
              attemptId: draft.attemptId,
              method: PaymentMethod.terminal,
              tenderedKopecks: 5000,
            ),
          ),
          throwsA(
            isA<PaymentException>()
                .having(
                  (e) => e.reason,
                  'reason',
                  PaymentFailureReason.terminalEndpointUnavailable,
                )
                .having((e) => e.attemptPinned, 'attemptPinned', isFalse),
          ),
        );

        verifyNever(
          () => repo.placeOrder(
            method: any(named: 'method'),
            tenderedKopecks: any(named: 'tenderedKopecks'),
            idempotencyKey: any(named: 'idempotencyKey'),
            lines: any(named: 'lines'),
          ),
        );
        expect(cart, isNotEmpty);
        expect(draft.method, PaymentMethod.cash);
      },
    );
  });

  group('parked cart and persisted key', () {
    test(
      'the attempt is persisted and the cart empties before placeOrder',
      () async {
        final request = await prepare(useCase);
        final draft = store.read(request.attemptId)!;

        stubPlaceOrder(({
          required idempotencyKey,
          required lines,
          required method,
          required tenderedKopecks,
        }) async {
          // By the time the server request exists, the attempt is locked and
          // the active cart is empty (parked).
          final persisted = store.read(draft.attemptId)!;
          expect(persisted.status, PaymentAttemptStatus.placing);
          expect(persisted.idempotencyKey, draft.idempotencyKey);
          expect(cart, isEmpty);
          expect(lines, draft.cartSnapshot);
          return _receipt(method: method);
        });

        await useCase(request);

        verify(
          () => repo.placeOrder(
            method: PaymentMethod.cash,
            tenderedKopecks: 6000,
            idempotencyKey: draft.idempotencyKey,
            lines: draft.cartSnapshot,
          ),
        ).called(1);
      },
    );

    test('completed sale removes the attempt record', () async {
      final request = await prepare(useCase);

      await useCase(request);

      expect(store.list(), isEmpty);
    });

    test(
      'a non-completed receipt is not success and keeps the attempt pinned',
      () async {
        final request = await prepare(useCase);
        stubPlaceOrder(
          ({
            required idempotencyKey,
            required lines,
            required method,
            required tenderedKopecks,
          }) async => _receipt(method: method, status: 'pending'),
        );

        final receipt = await useCase(request);

        expect(receipt.status, 'pending');
        final pinned = store.read(request.attemptId)!;
        expect(pinned.status, PaymentAttemptStatus.unresolved);
        expect(pinned.hadAmbiguousOutcome, isTrue);
        expect(pinned.cartSnapshot, hasLength(1));
        expect(cart, isEmpty);
      },
    );
  });

  group('ambiguous cash timeout', () {
    test(
      'timeout pins the key, parks the cart and retries with the same key/items',
      () async {
        final request = await prepare(useCase);
        final draft = store.read(request.attemptId)!;
        var calls = 0;
        stubPlaceOrder(({
          required idempotencyKey,
          required lines,
          required method,
          required tenderedKopecks,
        }) async {
          calls++;
          if (calls == 1) {
            throw const ApiException('Сервер не відповідає. Спробуйте ще раз.');
          }
          return _receipt(method: method);
        });

        await expectLater(
          () => useCase(request),
          throwsA(
            isA<PaymentException>().having(
              (e) => e.attemptPinned,
              'attemptPinned',
              isTrue,
            ),
          ),
        );

        // Pinned: key/snapshot remain and cannot be edited.
        final pinned = store.read(draft.attemptId)!;
        expect(pinned.status, PaymentAttemptStatus.unresolved);
        expect(pinned.hadAmbiguousOutcome, isTrue);
        expect(pinned.idempotencyKey, draft.idempotencyKey);
        expect(pinned.cartSnapshot, draft.cartSnapshot);
        expect(cart, isEmpty);
        await expectLater(
          () => store.save(pinned.copyWith(cartSnapshot: const [])),
          throwsA(isA<PaymentAttemptLockedException>()),
        );

        // A new sale starts in the active cart while the old attempt is pinned.
        final nextSale = _product(id: '2', name: 'Лате');
        cart = [nextSale];

        // Reopening/retrying the pinned attempt sends the parked snapshot/key,
        // not the new cart.
        await useCase(request);

        verify(
          () => repo.placeOrder(
            method: PaymentMethod.cash,
            tenderedKopecks: 6000,
            idempotencyKey: draft.idempotencyKey,
            lines: any(named: 'lines'),
          ),
        ).called(2);
        expect(store.list(), isEmpty);
        expect(cart, [nextSale], reason: 'the next sale is untouched');
      },
    );

    test(
      'switching method while unknown is rejected and keeps the key',
      () async {
        final request = await prepare(useCase);
        stubPlaceOrder(({
          required idempotencyKey,
          required lines,
          required method,
          required tenderedKopecks,
        }) async {
          throw const ApiException('timeout');
        });

        await expectLater(
          () => useCase(request),
          throwsA(isA<PaymentException>()),
        );

        await expectLater(
          () => useCase(
            PayOrderRequest(
              attemptId: request.attemptId,
              method: PaymentMethod.terminal,
              tenderedKopecks: 5000,
            ),
          ),
          throwsA(
            isA<PaymentException>()
                .having((e) => e.attemptPinned, 'attemptPinned', isTrue)
                .having(
                  (e) => e.message,
                  'message',
                  contains('Спосіб оплати не можна змінити'),
                ),
          ),
        );
        expect(store.read(request.attemptId)?.method, PaymentMethod.cash);
      },
    );

    test('a later 4xx after ambiguity does not rotate the key', () async {
      final request = await prepare(useCase);
      final key = store.read(request.attemptId)!.idempotencyKey;
      var calls = 0;
      stubPlaceOrder(({
        required idempotencyKey,
        required lines,
        required method,
        required tenderedKopecks,
      }) async {
        calls++;
        if (calls == 1) throw const ApiException('timeout');
        throw const ApiException('bad request', statusCode: 400);
      });

      await expectLater(
        () => useCase(request),
        throwsA(isA<PaymentException>()),
      );
      await expectLater(
        () => useCase(request),
        throwsA(
          isA<PaymentException>().having(
            (e) => e.attemptPinned,
            'attemptPinned',
            isTrue,
          ),
        ),
      );

      final pinned = store.read(request.attemptId)!;
      expect(pinned.idempotencyKey, key);
      expect(pinned.status, PaymentAttemptStatus.unresolved);
      expect(pinned.hadAmbiguousOutcome, isTrue);
      expect(cart, isEmpty);
    });

    test('a 409 on the first attempt keeps the key pinned', () async {
      final request = await prepare(useCase);
      final key = store.read(request.attemptId)!.idempotencyKey;
      stubPlaceOrder(({
        required idempotencyKey,
        required lines,
        required method,
        required tenderedKopecks,
      }) async {
        throw const ApiException('conflict', statusCode: 409);
      });

      await expectLater(
        () => useCase(request),
        throwsA(
          isA<PaymentException>().having(
            (e) => e.attemptPinned,
            'attemptPinned',
            isTrue,
          ),
        ),
      );

      final pinned = store.read(request.attemptId)!;
      expect(pinned.idempotencyKey, key);
      expect(pinned.status, PaymentAttemptStatus.unresolved);
      expect(pinned.hadAmbiguousOutcome, isTrue);
      expect(cart, isEmpty);
    });
  });

  group('definite no-order failures', () {
    test(
      'a first-attempt 4xx releases the attempt and restores the cart',
      () async {
        final request = await prepare(useCase);
        final draft = store.read(request.attemptId)!;
        stubPlaceOrder(({
          required idempotencyKey,
          required lines,
          required method,
          required tenderedKopecks,
        }) async {
          throw const ApiException('bad request', statusCode: 400);
        });

        await expectLater(
          () => useCase(request),
          throwsA(
            isA<PaymentException>().having(
              (e) => e.attemptPinned,
              'attemptPinned',
              isFalse,
            ),
          ),
        );

        expect(store.list(), isEmpty);
        expect(cart, draft.cartSnapshot);
      },
    );

    test('a closed shift on the first attempt releases and restores', () async {
      final request = await prepare(useCase);
      final draft = store.read(request.attemptId)!;
      stubPlaceOrder(({
        required idempotencyKey,
        required lines,
        required method,
        required tenderedKopecks,
      }) async {
        throw const ShiftClosedException();
      });

      await expectLater(
        () => useCase(request),
        throwsA(
          isA<PaymentException>().having(
            (e) => e.message,
            'message',
            'Зміну закрито — відкрийте зміну, щоб продавати.',
          ),
        ),
      );

      expect(store.list(), isEmpty);
      expect(cart, draft.cartSnapshot);
    });

    test(
      'a stale attempt id after release mints a new key for the fallback',
      () async {
        final request = await prepare(useCase);
        final firstKey = store.read(request.attemptId)!.idempotencyKey;
        var calls = 0;
        final keys = <String>[];
        stubPlaceOrder(({
          required idempotencyKey,
          required lines,
          required method,
          required tenderedKopecks,
        }) async {
          keys.add(idempotencyKey);
          calls++;
          if (calls == 1) {
            throw const ApiException('bad request', statusCode: 400);
          }
          return _receipt(method: method);
        });

        await expectLater(
          () => useCase(request),
          throwsA(isA<PaymentException>()),
        );

        await useCase(request);

        expect(keys, hasLength(2));
        expect(keys.first, firstKey);
        expect(keys.last, isNot(firstKey));
        expect(cart, isEmpty);
      },
    );
  });

  group('terminal attempts', () {
    test('order id is recorded before the charge hook runs', () async {
      final request = await prepare(useCase, method: PaymentMethod.terminal);
      final steps = <String>[];
      stubPlaceOrder(({
        required idempotencyKey,
        required lines,
        required method,
        required tenderedKopecks,
      }) async {
        steps.add('place');
        return _receipt(method: method, status: 'pending');
      });
      when(() => terminal.afterOrderCreated(any(), any())).thenAnswer((_) {
        steps.add('charge');
        final persisted = store.read(request.attemptId)!;
        expect(persisted.status, PaymentAttemptStatus.orderCreated);
        expect(persisted.orderId, '1');
        return Future.value(_receipt(method: PaymentMethod.terminal));
      });

      await useCase(request);

      expect(steps, ['place', 'charge']);
      expect(store.list(), isEmpty);
    });

    test(
      'a confirm failure stays unresolved and keeps the parked snapshot',
      () async {
        final request = await prepare(useCase, method: PaymentMethod.terminal);
        final draft = store.read(request.attemptId)!;
        when(() => terminal.afterOrderCreated(any(), any())).thenThrow(
          const PaymentException(
            'Не вдалося підтвердити оплату.',
            reason: PaymentFailureReason.verificationFailed,
          ),
        );

        await expectLater(
          () => useCase(request),
          throwsA(
            isA<PaymentException>()
                .having((e) => e.attemptPinned, 'attemptPinned', isTrue)
                .having(
                  (e) => e.reason,
                  'reason',
                  PaymentFailureReason.verificationFailed,
                ),
          ),
        );

        final pinned = store.read(draft.attemptId)!;
        expect(pinned.status, PaymentAttemptStatus.unresolved);
        expect(pinned.hadAmbiguousOutcome, isTrue);
        expect(pinned.cartSnapshot, draft.cartSnapshot);
        expect(cart, isEmpty);
      },
    );

    for (final reason in [
      PaymentFailureReason.terminalEndpointUnavailable,
      PaymentFailureReason.terminalUnavailable,
      PaymentFailureReason.terminalNotLaunched,
    ]) {
      test(
        'never-launched (${reason.name}) releases and restores for cash',
        () async {
          final request = await prepare(
            useCase,
            method: PaymentMethod.terminal,
          );
          final draft = store.read(request.attemptId)!;
          final oldKey = draft.idempotencyKey;
          when(
            () => terminal.afterOrderCreated(any(), any()),
          ).thenThrow(PaymentException('not launched', reason: reason));
          final keys = <String>[];
          var calls = 0;
          stubPlaceOrder(({
            required idempotencyKey,
            required lines,
            required method,
            required tenderedKopecks,
          }) async {
            calls++;
            keys.add(idempotencyKey);
            if (calls == 1) {
              return _receipt(method: method, status: 'pending');
            }
            return _receipt(method: method);
          });

          await expectLater(
            () => useCase(request),
            throwsA(
              isA<PaymentException>().having(
                (e) => e.attemptPinned,
                'attemptPinned',
                isFalse,
              ),
            ),
          );

          expect(store.list(), isEmpty);
          expect(cart, draft.cartSnapshot);

          // Fallback cash payment uses the restored cart with a new key.
          await useCase(
            PayOrderRequest(
              attemptId: request.attemptId,
              method: PaymentMethod.cash,
              tenderedKopecks: 5000,
            ),
          );
          expect(keys.first, oldKey);
          expect(keys.last, isNot(oldKey));
          expect(store.list(), isEmpty);
        },
      );
    }

    test('a cancellation after launch keeps the pinned attempt', () async {
      final request = await prepare(useCase, method: PaymentMethod.terminal);
      final draft = store.read(request.attemptId)!;
      when(
        () => terminal.afterOrderCreated(any(), any()),
      ).thenThrow(const PaymentCancelledException());

      await expectLater(
        () => useCase(request),
        throwsA(isA<PaymentCancelledException>()),
      );

      final pinned = store.read(draft.attemptId)!;
      expect(pinned.status, PaymentAttemptStatus.unresolved);
      expect(pinned.hadAmbiguousOutcome, isTrue);
      expect(pinned.cartSnapshot, draft.cartSnapshot);
      expect(cart, isEmpty);
    });

    test('a post-launch terminal failure pins the attempt', () async {
      final request = await prepare(useCase, method: PaymentMethod.terminal);
      when(() => terminal.afterOrderCreated(any(), any())).thenThrow(
        const PaymentException(
          'declined',
          reason: PaymentFailureReason.terminalDeclined,
        ),
      );

      await expectLater(
        () => useCase(request),
        throwsA(
          isA<PaymentException>()
              .having((e) => e.attemptPinned, 'attemptPinned', isTrue)
              .having(
                (e) => e.reason,
                'reason',
                PaymentFailureReason.terminalDeclined,
              ),
        ),
      );

      expect(
        store.read(request.attemptId)?.status,
        PaymentAttemptStatus.unresolved,
      );
      expect(cart, isEmpty);
    });
  });

  group('sequence', () {
    test('pay → placeOrder → afterOrderCreated with the snapshot', () async {
      final request = await prepare(useCase);
      final draft = store.read(request.attemptId)!;
      when(
        () => cash.afterOrderCreated(any(), any()),
      ).thenAnswer((inv) async => inv.positionalArguments[0] as OrderReceipt);

      await useCase(request);

      final payment =
          verify(() => cash.pay(captureAny())).captured.single
              as PaymentRequest;
      expect(payment.amountKopecks, 5000);
      expect(payment.tenderedKopecks, 6000);
      expect(payment.currency, 'UAH');
      verify(
        () => repo.placeOrder(
          method: PaymentMethod.cash,
          tenderedKopecks: 6000,
          idempotencyKey: draft.idempotencyKey,
          lines: any(named: 'lines'),
        ),
      ).called(1);
    });

    test('placeOrder is NOT called when pay fails', () async {
      final request = await prepare(useCase);
      when(() => cash.pay(any())).thenThrow(const PaymentException('nope'));

      await expectLater(
        () => useCase(request),
        throwsA(
          isA<PaymentException>().having(
            (e) => e.attemptPinned,
            'attemptPinned',
            isTrue,
          ),
        ),
      );

      verifyNever(
        () => repo.placeOrder(
          method: any(named: 'method'),
          tenderedKopecks: any(named: 'tenderedKopecks'),
          idempotencyKey: any(named: 'idempotencyKey'),
          lines: any(named: 'lines'),
        ),
      );
      expect(store.read(request.attemptId), isNotNull);
    });

    test('afterOrderCreated is NOT called when placeOrder fails', () async {
      final request = await prepare(useCase, method: PaymentMethod.terminal);
      stubPlaceOrder(({
        required idempotencyKey,
        required lines,
        required method,
        required tenderedKopecks,
      }) async {
        throw const ApiException('boom', statusCode: 500);
      });

      await expectLater(
        () => useCase(request),
        throwsA(isA<PaymentException>()),
      );

      verifyNever(() => terminal.afterOrderCreated(any(), any()));
    });
  });

  test('a pinned key survives an app restart and is reused on retry', () async {
    final request = await prepare(useCase);
    final draft = store.read(request.attemptId)!;
    final keys = <String>[];
    var calls = 0;
    stubPlaceOrder(({
      required idempotencyKey,
      required lines,
      required method,
      required tenderedKopecks,
    }) async {
      keys.add(idempotencyKey);
      calls++;
      if (calls == 1) throw const ApiException('timeout');
      return _receipt(method: method);
    });

    await expectLater(() => useCase(request), throwsA(isA<PaymentException>()));

    final restartedStore = PaymentAttemptStore(prefs);
    final restarted = PayOrderUseCase(
      ordersRepository: repo,
      attemptStore: restartedStore,
      cash: cash,
      terminal: terminal,
      paymentConfig: PaymentConfig(
        Talker(settings: TalkerSettings(useConsoleLogs: false)),
        terminalPaymentsEnabled: true,
      ),
    );
    await restarted.recover();
    expect(
      restartedStore.read(request.attemptId)?.idempotencyKey,
      draft.idempotencyKey,
    );

    await restarted(request);

    expect(keys, [draft.idempotencyKey, draft.idempotencyKey]);
    expect(restartedStore.list(), isEmpty);
  });

  group('recover', () {
    test(
      'draft restores the parked snapshot into an empty active cart',
      () async {
        final draft = await useCase.ensureDraft();
        cart = [];

        await useCase.recover();

        expect(cart, draft.cartSnapshot);
        expect(store.list(), isEmpty);
      },
    );

    test(
      'draft is kept when the active cart is still present (screen rebuild)',
      () async {
        final draft = await useCase.ensureDraft();

        await useCase.recover();

        expect(store.read(draft.attemptId)?.status, PaymentAttemptStatus.draft);
      },
    );

    test(
      'placing attempt becomes pinned unresolved and is not restored',
      () async {
        final draft = await useCase.ensureDraft();
        cart = [];
        await store.save(
          store
              .read(draft.attemptId)!
              .copyWith(status: PaymentAttemptStatus.placing),
        );

        await useCase.recover();

        final recovered = store.read(draft.attemptId)!;
        expect(recovered.status, PaymentAttemptStatus.unresolved);
        expect(recovered.hadAmbiguousOutcome, isTrue);
        expect(cart, isEmpty);
      },
    );

    test('orderCreated/unresolved recovery stays pinned', () async {
      final draft = await useCase.ensureDraft();
      cart = [];
      await store.save(
        store
            .read(draft.attemptId)!
            .copyWith(status: PaymentAttemptStatus.orderCreated, orderId: '55'),
      );

      await useCase.recover();

      final recovered = store.read(draft.attemptId)!;
      expect(recovered.status, PaymentAttemptStatus.unresolved);
      expect(recovered.hadAmbiguousOutcome, isTrue);
      expect(recovered.orderId, '55');
      expect(cart, isEmpty);
    });
  });

  group('active handler lifecycle', () {
    test(
      'active handler is cleared after success (cancel is a no-op)',
      () async {
        final request = await prepare(useCase, method: PaymentMethod.terminal);

        await useCase(request);
        useCase.cancel();

        verifyNever(() => terminal.cancel());
      },
    );

    test(
      'active handler is cleared after pay failure (cancel is a no-op)',
      () async {
        final request = await prepare(useCase);
        when(() => cash.pay(any())).thenThrow(const PaymentException('nope'));

        await expectLater(
          () => useCase(request),
          throwsA(isA<PaymentException>()),
        );
        useCase.cancel();

        verifyNever(() => cash.cancel());
      },
    );

    test(
      'cancel delegates to the in-flight handler during the charge',
      () async {
        final request = await prepare(useCase, method: PaymentMethod.terminal);
        final completer = Completer<OrderReceipt>();
        when(
          () => terminal.afterOrderCreated(any(), any()),
        ).thenAnswer((_) => completer.future);

        final future = useCase(request);
        await Future<void>.delayed(Duration.zero);
        useCase.cancel();
        verify(() => terminal.cancel()).called(1);

        completer.completeError(const PaymentException('done'));
        await expectLater(future, throwsA(isA<PaymentException>()));
      },
    );

    test('cancel is a harmless no-op when no payment is active', () {
      expect(() => useCase.cancel(), returnsNormally);
      verifyNever(() => terminal.cancel());
      verifyNever(() => cash.cancel());
    });
  });
}
