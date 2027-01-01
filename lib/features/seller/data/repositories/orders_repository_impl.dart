import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:prro/core/config/env.dart';
import 'package:prro/core/data/outlet_scope.dart';
import 'package:prro/core/domain/bean.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/domain/drink_option.dart';
import 'package:prro/core/domain/measure_unit.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/network/api_client_i.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/core/utils/envelope.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/seller/domain/cart.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';
import 'package:shared_preferences/shared_preferences.dart';

@Singleton(as: OrdersRepositoryI)
@Environment('prod')
class OrdersRepositoryImpl implements OrdersRepositoryI {
  OrdersRepositoryImpl({
    required this._apiClient,
    required this._prefs,
    required this._outlets,
  });
  final ApiClientI _apiClient;

  /// Kept only for the receipt's cashier name; the outlet id comes from the
  /// injected [OutletSession], like everywhere else.
  final SharedPreferences _prefs;
  final OutletSession _outlets;

  /// The cart itself lives in the domain (`Cart`) — one implementation shared
  /// with the mock repository, so the mock walk exercises production cart
  /// behaviour (`resetForNewSession` exactness included).
  final Cart _cart = Cart();

  @override
  List<Product> get products => _cart.products;

  @override
  Decimal get totalPrice => _cart.totalPrice;

  @override
  void addProduct(Product product) => _cart.addProduct(product);

  @override
  void removeProduct(Product product) => _cart.removeProduct(product);

  @override
  void deleteProductLine(Product product) => _cart.deleteProductLine(product);

  @override
  void clearProducts() => _cart.clearProducts();

  @override
  void restoreProducts(List<Product> products) =>
      _cart.restoreProducts(products);

  /// See [OrdersRepositoryI.resetForNewSession] and [Cart.resetForNewSession]:
  /// the cart is the only session-scoped state this singleton holds, so the
  /// reset is the clear — the point is *when* it runs (every login and every
  /// session end), not a second, subtly different clear path that can drift.
  @override
  void resetForNewSession() => _cart.resetForNewSession();

  @override
  void updateOptions(
    String lineId,
    List<SelectedOption> options, {
    Bean? bean,
    Decimal? quantity,
  }) => _cart.updateOptions(lineId, options, bean: bean, quantity: quantity);

  /// `POST /orders` and `POST /orders/{id}/confirm` answer with the same receipt
  /// envelope, so the parse is shared. The store/cashier names are local-only
  /// fields the backend does not return.
  OrderReceipt _receipt(Response<dynamic> response) => OrderReceipt.fromJson(
    // A body with no object payload is a protocol violation: fail rather than
    // invent an empty receipt.
    unwrapPayload(response.data)!,
    storeName: Env.storeName,
    cashierName: _prefs.getString('username') ?? '',
  );

  @override
  Future<OrderReceipt> placeOrder({
    required PaymentMethod method,
    required int tenderedKopecks,
    required String idempotencyKey,
    required List<Product> lines,
  }) => dioGuard(
    () async {
      final outletId = _outlets.id();
      // Backend expects quantities/amounts as decimal STRINGS. The selected
      // bean is just another option, so it folds into the line's `options`
      // array. The lines come from the persisted attempt snapshot, never the
      // live active cart.
      final productsJson = lines.map((p) {
        final options = <Map<String, dynamic>>[
          for (final o in p.selectedOptions)
            {'option_id': o.optionId, 'quantity': o.quantity},
          if (p.selectedBean != null)
            {'option_id': p.selectedBean!.id, 'quantity': 1},
        ];
        return {
          'id': int.tryParse(p.id) ?? p.id,
          // Decimal string at the unit's precision ("0.250" for kg, "2" for
          // pcs).
          'quantity': p.quantity.toStringAsFixed(unitScale(p.unit)),
          if (options.isNotEmpty) 'options': options,
        };
      }).toList();

      final response = await _apiClient.post(
        '/retail-outlets/$outletId/orders',
        data: {
          // `type` is required by the backend (`oneof=cash card`); `terminal`
          // travels as `card` and produces a `pending` order that the terminal
          // flow confirms afterwards.
          'type': method.wire,
          'products': productsJson,
          'payment': {
            'method': method.wire,
            'amount': formatAmount(tenderedKopecks),
          },
        },
        idempotencyKey: idempotencyKey,
      );
      return _receipt(response);
    },
    // A 404 from the order route means the seller's shift was closed on
    // another device (the backend has no open-shift 409 for this). Report the
    // fact; `PayOrderUseCase` turns it into the wording the seller sees, since
    // a message thrown from here never reaches the UI.
    onError: (e) =>
        e.response?.statusCode == 404 ? const ShiftClosedException() : null,
  );

  @override
  Future<OrderReceipt> confirmOrder(int orderId) => dioGuard(() async {
    final response = await _apiClient.post('/orders/$orderId/confirm');
    return _receipt(response);
  });
}
