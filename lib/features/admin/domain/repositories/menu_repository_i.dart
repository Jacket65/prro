import 'package:prro/features/admin/data/models/menu.dart';

/// The menu module's admin routes on the box. Every route is outlet-scoped
/// through the till's ids, so the menu never creates or deletes products:
/// that stays in the catalog, the menu only decorates what the till sells.
///
/// PUTs replace the menu data of one record and need no `Idempotency-Key`;
/// uploads are multipart PUTs with one `image` field and answer
/// `{"data": {"url": "..."}}`.
abstract interface class MenuRepositoryI {
  /// `GET /retail-outlets/{outletId}/menu`
  Future<MenuTree> fetchMenu(int outletId);

  /// `PUT /menu/categories/{id}`
  Future<void> updateCategory(MenuCategory category);

  /// `PUT /retail-outlets/{outletId}/menu/categories/order` with `{"ids": []}`
  Future<void> reorderCategories(int outletId, List<int> categoryIds);

  /// `PUT /menu/products/{id}`
  Future<void> updateProduct(MenuProduct product);

  /// `PUT /menu/categories/{categoryId}/products/order`
  Future<void> reorderProducts(int categoryId, List<int> productIds);

  /// `PUT /menu/variants/{id}`
  Future<void> updateVariant(MenuVariant variant);

  /// `PUT /menu/products/{productId}/variants/order`
  Future<void> reorderVariants(int productId, List<int> variantIds);

  /// `PUT /menu/variants/{id}/availability` with `{"is_available": bool}`:
  /// the stop-list, one tap for the barista.
  Future<void> setAvailability(int variantId, {required bool available});

  /// `PUT /menu/products/{id}/image` (multipart). Returns the new URL.
  Future<String> uploadProductImage(int productId, MenuUpload file);

  /// `DELETE /menu/products/{id}/image`
  Future<void> deleteProductImage(int productId);

  /// `PUT /retail-outlets/{outletId}/menu/venue`
  Future<void> updateVenue(int outletId, Venue venue);

  /// `PUT /retail-outlets/{outletId}/menu/venue/cover` (multipart).
  Future<String> uploadVenueCover(int outletId, MenuUpload file);

  /// `DELETE /retail-outlets/{outletId}/menu/venue/cover`
  Future<void> deleteVenueCover(int outletId);
}
