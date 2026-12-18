import 'package:decimal/decimal.dart';
import 'package:injectable/injectable.dart';
import 'package:prro/core/network/api_client_i.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/core/utils/envelope.dart';
import 'package:prro/core/utils/uuid.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';

/// Every admin-panel call to the backend, one method per route.
///
/// The requests go through the app's [ApiClientI], so they carry the session
/// token and its refresh. Each call runs inside [dioGuard], which turns a
/// transport failure into an [ApiException] with a Ukrainian message. POSTs
/// behind the backend's idempotency middleware get a fresh key per call: the
/// panel never retries on its own, so one user action is one key.
///
/// The mock environment swaps it for `AdminPanelApiMock`.
@Environment('prod')
@singleton
class AdminPanelApi {
  AdminPanelApi(this._api);

  final ApiClientI _api;

  Future<List<T>> _list<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Map<String, dynamic>? query,
  }) => dioGuard(() async {
    final response = await _api.get(path, queryParameters: query);
    return unwrapList(response.data, fromJson);
  });

  Future<void> _post(String path, Object data, {bool idempotent = true}) =>
      dioGuard(() async {
        await _api.post(
          path,
          data: data,
          idempotencyKey: idempotent ? uuidV4() : null,
        );
      });

  Future<void> _patch(String path, Object data) =>
      dioGuard(() => _api.patch(path, data: data));

  Future<void> _delete(String path) => dioGuard(() => _api.delete(path));

  // ── Outlets ──
  Future<List<Outlet>> outlets() => _list('/retail-outlets/', Outlet.fromJson);

  Future<void> createOutlet(String name) =>
      _post('/retail-outlets/', {'name': name});

  Future<void> renameOutlet(int id, String name) =>
      _patch('/retail-outlets/$id', {'name': name});

  Future<void> deleteOutlet(int id) => _delete('/retail-outlets/$id');

  // ── Staff ──
  Future<List<StaffMember>> staff(int outletId) =>
      _list('/retail-outlets/$outletId/users', StaffMember.fromJson);

  Future<void> createStaff(
    int outletId, {
    required String firstName,
    required String lastName,
    required String login,
    required StaffRole role,
    required String password,
  }) => _post('/retail-outlets/$outletId/users', {
    'first_name': firstName,
    'last_name': lastName,
    'login': login,
    'role': role.name,
    'password': password,
  }, idempotent: false);

  /// Only the fields that changed are sent; an empty [password] keeps the old
  /// one.
  Future<void> updateStaff(
    int outletId,
    int userId, {
    required String firstName,
    required String lastName,
    required String login,
    StaffRole? role,
    String password = '',
  }) => _patch('/retail-outlets/$outletId/users/$userId', {
    'first_name': firstName,
    'last_name': lastName,
    'login': login,
    'role': ?role?.name,
    if (password.isNotEmpty) 'password': password,
  });

  Future<void> deleteStaff(int outletId, int userId) =>
      _delete('/retail-outlets/$outletId/users/$userId');

  // ── Catalog: categories and products ──
  Future<List<Category>> categories(int outletId) =>
      _list('/retail-outlets/$outletId/categories', Category.fromJson);

  Future<void> createCategory(int outletId, String name) =>
      _post('/retail-outlets/$outletId/categories', {'name': name});

  Future<void> renameCategory(int id, String name) =>
      _patch('/categories/$id', {'name': name});

  Future<void> deleteCategory(int id) => _delete('/categories/$id');

  Future<List<Product>> products(int categoryId) =>
      _list('/categories/$categoryId/products', Product.fromJson);

  /// Outlet-wide full-text search by product name.
  Future<List<Product>> searchProducts(int outletId, String query) => _list(
    '/retail-outlets/$outletId/products',
    Product.fromJson,
    query: {'q': query},
  );

  Future<void> createProduct(int categoryId, String name) =>
      _post('/categories/$categoryId/products', {'name': name});

  Future<void> renameProduct(int id, String name) =>
      _patch('/products/$id', {'name': name});

  Future<void> deleteProduct(int id) => _delete('/products/$id');

  // ── Catalog: variants, recipes, options ──
  Future<List<Variant>> variants(int productId) =>
      _list('/products/$productId/variants', Variant.fromJson);

  /// The backend requires at least one recipe line per variant.
  Future<void> createVariant(
    int productId, {
    required String name,
    required Decimal price,
    required List<RecipeLine> recipe,
  }) => _post('/products/$productId/variants', {
    'name': name,
    'price': price.toString(),
    'ingredients': [for (final line in recipe) line.toJson()],
  });

  Future<List<RecipeLine>> recipe(int variantId) =>
      _list('/variants/$variantId/recipe', RecipeLine.fromJson);

  /// Replaces the whole recipe; an empty list clears it.
  Future<void> replaceRecipe(int variantId, List<RecipeLine> lines) =>
      dioGuard(() async {
        final response = await _api.put(
          '/variants/$variantId/recipe',
          data: [for (final line in lines) line.toJson()],
        );
        // Backend defect B1: the handler is a stub that answers
        // `200 {"data": null}` and stores nothing. Reporting that as a success
        // would tell the admin the recipe was saved when it was not.
        if (unwrapData(response.data) == null) {
          throw ApiException(
            'Сервер не зберіг рецепт.',
            code: 'internal_error',
            statusCode: response.statusCode,
          );
        }
      });

  Future<List<OptionGroup>> variantOptions(int variantId) =>
      _list('/variants/$variantId/options', OptionGroup.fromJson);

  Future<void> attachOptionGroups(int variantId, List<int> groupIds) =>
      _post('/variants/$variantId/option-groups', {'group_ids': groupIds});

  Future<List<OptionGroup>> optionGroups(int outletId) =>
      _list('/retail-outlets/$outletId/option-groups', OptionGroup.fromJson);

  Future<void> createOptionGroup(
    int outletId, {
    required String name,
    required SelectionType selectionType,
    required bool isRequired,
    required List<OptionDraft> options,
  }) => _post('/retail-outlets/$outletId/option-groups', {
    'name': name,
    'selection_type': selectionType.name,
    'is_required': isRequired,
    'options': [for (final option in options) option.toJson()],
  });

  // ── Stock ──
  Future<List<Ingredient>> ingredients(int outletId) =>
      _list('/retail-outlets/$outletId/ingredients', Ingredient.fromJson);

  Future<List<Unit>> units() => _list('/measure-units', Unit.fromJson);

  /// [quantity] is the opening stock; the backend books it as an `in`
  /// movement, so it shows up in the stock ledger.
  Future<void> createIngredient(
    int outletId, {
    required String name,
    required int unitId,
    required Decimal costPerUnit,
    required Decimal quantity,
    Decimal? minStockAlert,
  }) => _post('/retail-outlets/$outletId/ingredients', {
    'name': name,
    'unit_id': unitId,
    'cost_per_unit': costPerUnit.toString(),
    'quantity': quantity.toString(),
    'min_stock_alert': ?minStockAlert?.toString(),
  });

  /// The stock quantity is not editable here: it changes only through
  /// movements (sales and [receiveStock]).
  Future<void> updateIngredient(
    int id, {
    required String name,
    required int unitId,
    required Decimal costPerUnit,
    Decimal? minStockAlert,
  }) => _patch('/ingredients/$id', {
    'name': name,
    'unit_id': unitId,
    'cost_per_unit': costPerUnit.toString(),
    'min_stock_alert': ?minStockAlert?.toString(),
  });

  Future<void> deleteIngredient(int id) => _delete('/ingredients/$id');

  /// Goods receipt: one `in` movement per line.
  Future<void> receiveStock(
    int outletId,
    List<RecipeLine> items, {
    String note = '',
  }) => _post('/retail-outlets/$outletId/stock/receipts', {
    'items': [for (final item in items) item.toJson()],
    if (note.isNotEmpty) 'note': note,
  });

  // ── Shifts ──
  /// The open shift, or `null` when the outlet has none (the backend answers
  /// 404).
  Future<CurrentShift?> currentShift(int outletId) async {
    try {
      return await dioGuard(() async {
        final response = await _api.get(
          '/retail-outlets/$outletId/shift/current',
        );
        final data = unwrapPayload(response.data);
        return data == null ? null : CurrentShift.fromJson(data);
      });
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }
}
