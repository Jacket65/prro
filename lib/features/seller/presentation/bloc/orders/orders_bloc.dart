import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:prro/core/domain/bean.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/domain/drink_option.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/core/utils/uuid.dart';
import 'package:prro/features/payment/domain/payment_exceptions.dart';
import 'package:prro/features/seller/domain/entities/payment_attempt.dart';
import 'package:prro/features/seller/domain/payment/pay_order_request.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';
import 'package:prro/features/seller/domain/usecases/pay_order_use_case.dart';

part 'orders_bloc.freezed.dart';
part 'orders_event.dart';
part 'orders_state.dart';

class OrdersBloc extends Bloc<OrdersEvent, OrdersState> {
  OrdersBloc({required this._ordersRepository, required this._payOrder})
    : super(const OrdersInitial()) {
    on<OrdersStarted>(_onOrdersStarted);
    on<AddProduct>(_onAddProduct);
    on<RemoveProduct>(_onRemoveProduct);
    on<DeleteProductLine>(_onDeleteProductLine);
    on<ClearProducts>(_onClearProducts);
    on<PayOrder>(_onPayOrder);
    on<CancelPayment>(_onCancelPayment);
    on<AcknowledgePayment>(_onAcknowledgePayment);
    on<UpdateOptions>(_onUpdateOptions);
    add(const OrdersStarted());
  }
  final OrdersRepositoryI _ordersRepository;
  final PayOrderUseCase _payOrder;

  final Completer<void> _readyCompleter = Completer<void>();
  Future<void> get _ready => _readyCompleter.future;
  PaymentAttempt? _activeAttempt;

  /// The draft/pinned attempt currently associated with the payment dialog.
  PaymentAttempt? get activeAttempt => _activeAttempt;

  Future<void> _onOrdersStarted(
    OrdersStarted event,
    Emitter<OrdersState> emit,
  ) async {
    try {
      await _payOrder.recover();
    } on Object {
      // Recovery must not wedge the till; the persisted record stays in
      // storage and the banner can still resolve it.
    }
    _activeAttempt = _payOrder.currentAttempt;
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.complete();
    }
    if (isClosed) return;
    if (_ordersRepository.products.isNotEmpty) {
      emit(_buildUpdatedState());
    }
  }

  /// Reserves the active cart's draft attempt (stable key/method across dialog
  /// reopens). Called when the payment dialog is about to open.
  Future<PaymentAttempt> ensurePaymentAttempt({
    PaymentMethod method = PaymentMethod.cash,
  }) async {
    await _ready;
    final attempt = await _payOrder.ensureDraft(method: method);
    _activeAttempt = attempt;
    return attempt;
  }

  /// Persists the cashier's method choice on the draft attempt; a pinned
  /// attempt refuses a method change.
  Future<void> updatePaymentMethod(
    String attemptId,
    PaymentMethod method,
  ) async {
    await _ready;
    try {
      _activeAttempt = await _payOrder.selectDraftMethod(attemptId, method);
    } on PaymentException {
      _activeAttempt = _payOrder.currentAttempt ?? _activeAttempt;
    }
  }

  Future<void> _onUpdateOptions(
    UpdateOptions event,
    Emitter<OrdersState> emit,
  ) async {
    await _ready;
    _ordersRepository.updateOptions(
      event.lineId,
      event.options,
      bean: event.bean,
      quantity: event.quantity,
    );
    emit(_buildUpdatedState());
  }

  Future<void> _onAddProduct(
    AddProduct event,
    Emitter<OrdersState> emit,
  ) async {
    await _ready;
    _ordersRepository.addProduct(event.product);
    emit(_buildUpdatedState());
  }

  Future<void> _onRemoveProduct(
    RemoveProduct event,
    Emitter<OrdersState> emit,
  ) async {
    await _ready;
    _ordersRepository.removeProduct(event.product);
    if (_ordersRepository.products.isEmpty) {
      await _payOrder.discardDraft();
      _activeAttempt = _payOrder.currentAttempt;
      emit(const OrdersInitial());
    } else {
      emit(_buildUpdatedState());
    }
  }

  Future<void> _onDeleteProductLine(
    DeleteProductLine event,
    Emitter<OrdersState> emit,
  ) async {
    await _ready;
    _ordersRepository.deleteProductLine(event.product);
    if (_ordersRepository.products.isEmpty) {
      await _payOrder.discardDraft();
      _activeAttempt = _payOrder.currentAttempt;
      emit(const OrdersInitial());
    } else {
      emit(_buildUpdatedState());
    }
  }

  Future<void> _onClearProducts(
    ClearProducts event,
    Emitter<OrdersState> emit,
  ) async {
    await _ready;
    _ordersRepository.clearProducts();
    await _payOrder.discardDraft();
    _activeAttempt = _payOrder.currentAttempt;
    emit(const OrdersInitial());
  }

  /// Id of the payment attempt currently being processed, or `null` when idle.
  ///
  /// Used to (a) serialize payments — a second [PayOrder] while one is in
  /// flight is dropped rather than starting a concurrent charge, and (b) reject
  /// a stale async result: only the outcome that matches the active
  /// `paymentId` is allowed to change state. Assigning it synchronously before
  /// the first `await` makes the guard race-free on the single Dart isolate.
  String? _currentPaymentId;

  Future<void> _onPayOrder(PayOrder event, Emitter<OrdersState> emit) async {
    // Serialize: ignore a second payment attempt while one is active. This is
    // stronger than the `state is OrdersPaymentProcessing` check and prevents
    // any concurrent charge even if two events arrive back-to-back.
    if (_currentPaymentId != null) {
      return;
    }
    final paymentId = uuidV4();
    _currentPaymentId = paymentId;
    await _ready;

    emit(
      OrdersPaymentProcessing(
        method: event.method,
        total: _ordersRepository.totalPrice,
      ),
    );
    try {
      final receipt = await _payOrder(
        PayOrderRequest(
          attemptId: event.attemptId,
          method: event.method,
          tenderedKopecks: event.tenderedKopecks,
        ),
      );
      _activeAttempt = _payOrder.currentAttempt;
      // Stale guard: a newer payment (or a cancelled/closed bloc) may have
      // superseded this attempt by the time the future resolves.
      if (_currentPaymentId != paymentId) return;
      if (receipt.status == 'completed') {
        // The active cart was parked before placeOrder; on success the parked
        // snapshot is discarded and the empty active cart belongs to the next
        // sale. Never clear the live cart here (it may be another customer's).
        emit(OrdersPaymentSuccess(receipt));
      } else {
        emit(
          OrdersUnresolved(
            message:
                'Замовлення №${receipt.orderId} не підтверджено. '
                'Перевірте статус оплати.',
            attemptId: _activeAttempt?.attemptId ?? event.attemptId,
            method: event.method,
          ),
        );
      }
    } on PaymentCancelledException {
      _activeAttempt = _payOrder.currentAttempt;
      if (_currentPaymentId != paymentId) return;
      emit(
        OrdersUnresolved(
          message:
              'Оплату не підтверджено. Перевірте статус у банківському '
              'застосунку.',
          attemptId: _activeAttempt?.attemptId ?? event.attemptId,
          method: event.method,
        ),
      );
    } on PaymentException catch (e) {
      _activeAttempt = _payOrder.currentAttempt;
      if (_currentPaymentId != paymentId) return;
      if (e.attemptPinned) {
        emit(
          OrdersUnresolved(
            message: e.message,
            attemptId: _activeAttempt?.attemptId ?? event.attemptId,
            method: event.method,
          ),
        );
      } else {
        emit(
          OrdersError(
            message: e.message,
            products: _ordersRepository.products,
            total: _ordersRepository.totalPrice,
          ),
        );
      }
    } on ApiException catch (e) {
      // Defense in depth: most failures are already translated to
      // PaymentException by the payment boundary, but a repository exception
      // that escaped is still surfaced safely.
      _activeAttempt = _payOrder.currentAttempt;
      if (_currentPaymentId != paymentId) return;
      emit(
        OrdersError(
          message: e.message,
          products: _ordersRepository.products,
          total: _ordersRepository.totalPrice,
        ),
      );
    } on Object {
      _activeAttempt = _payOrder.currentAttempt;
      if (_currentPaymentId != paymentId) return;
      emit(
        OrdersError(
          message: 'Не вдалося оплатити. Спробуйте ще раз.',
          products: _ordersRepository.products,
          total: _ordersRepository.totalPrice,
        ),
      );
    } finally {
      // Only reset our own attempt so a newer, in-flight payment is never
      // clobbered.
      if (_currentPaymentId == paymentId) {
        _currentPaymentId = null;
      }
    }
  }

  Future<void> _onCancelPayment(
    CancelPayment _,
    Emitter<OrdersState> _,
  ) async => _payOrder.cancel();

  void _onAcknowledgePayment(
    AcknowledgePayment event,
    Emitter<OrdersState> emit,
  ) {
    if (_ordersRepository.products.isEmpty) {
      emit(const OrdersInitial());
    } else {
      emit(_buildUpdatedState());
    }
  }

  OrdersUpdated _buildUpdatedState() {
    return OrdersUpdated(
      products: _ordersRepository.products,
      total: _ordersRepository.totalPrice,
    );
  }
}
