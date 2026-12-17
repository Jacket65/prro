import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:prro/core/network/api_client_i.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/core/utils/envelope.dart';
import 'package:prro/core/utils/json.dart';
import 'package:prro/features/admin/data/models/menu.dart';
import 'package:prro/features/admin/domain/repositories/menu_repository_i.dart';

@Environment('prod')
@Singleton(as: MenuRepositoryI)
class MenuRepositoryImpl implements MenuRepositoryI {
  MenuRepositoryImpl(this._api);

  final ApiClientI _api;

  Future<void> _put(String path, Object data) =>
      dioGuard(() => _api.put(path, data: data));

  Future<void> _delete(String path) => dioGuard(() => _api.delete(path));

  /// Dio replaces the client's default JSON content type with
  /// `multipart/form-data; boundary=…` for a [FormData] body.
  Future<String> _upload(String path, MenuUpload file) => dioGuard(() async {
    final response = await _api.put(
      path,
      data: FormData.fromMap({
        'image': MultipartFile.fromBytes(file.bytes, filename: file.fileName),
      }),
    );
    final url = parseString(unwrapPayload(response.data)?['url']);
    if (url.isEmpty) {
      throw const FormatException('Сервер не повернув адресу зображення');
    }
    return url;
  });

  @override
  Future<MenuTree> fetchMenu(int outletId) => dioGuard(() async {
    final response = await _api.get('/retail-outlets/$outletId/menu');
    final tree = unwrapObject(response.data, MenuTree.fromJson);
    if (tree == null) {
      throw const FormatException('Сервер не повернув меню');
    }
    return tree;
  });

  @override
  Future<void> updateCategory(MenuCategory category) =>
      _put('/menu/categories/${category.categoryId}', category.toJson());

  @override
  Future<void> reorderCategories(int outletId, List<int> categoryIds) => _put(
    '/retail-outlets/$outletId/menu/categories/order',
    {'ids': categoryIds},
  );

  @override
  Future<void> updateProduct(MenuProduct product) =>
      _put('/menu/products/${product.productId}', product.toJson());

  @override
  Future<void> reorderProducts(int categoryId, List<int> productIds) =>
      _put('/menu/categories/$categoryId/products/order', {'ids': productIds});

  @override
  Future<void> updateVariant(MenuVariant variant) =>
      _put('/menu/variants/${variant.variantId}', variant.toJson());

  @override
  Future<void> reorderVariants(int productId, List<int> variantIds) =>
      _put('/menu/products/$productId/variants/order', {'ids': variantIds});

  @override
  Future<void> setAvailability(int variantId, {required bool available}) =>
      _put('/menu/variants/$variantId/availability', {
        'is_available': available,
      });

  @override
  Future<String> uploadProductImage(int productId, MenuUpload file) =>
      _upload('/menu/products/$productId/image', file);

  @override
  Future<void> deleteProductImage(int productId) =>
      _delete('/menu/products/$productId/image');

  @override
  Future<void> updateVenue(int outletId, Venue venue) =>
      _put('/retail-outlets/$outletId/menu/venue', venue.toJson());

  @override
  Future<String> uploadVenueCover(int outletId, MenuUpload file) =>
      _upload('/retail-outlets/$outletId/menu/venue/cover', file);

  @override
  Future<void> deleteVenueCover(int outletId) =>
      _delete('/retail-outlets/$outletId/menu/venue/cover');
}
