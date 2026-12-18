import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:injectable/injectable.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/features/admin/data/models/menu.dart';
import 'package:prro/features/admin/domain/repositories/menu_repository_i.dart';

/// The menu module in memory, seeded per outlet on first read, so the menu
/// screens can be clicked through without a backend. Uploaded images come
/// back as `data:` URLs, which the panel decodes like any other image URL.
@Environment('mock')
@Singleton(as: MenuRepositoryI)
class MenuRepositoryMock implements MenuRepositoryI {
  final Map<int, _OutletMenu> _outlets = {};
  int _nextId = 1;

  static const _latency = Duration(milliseconds: 250);

  Future<void> _wait() => Future<void>.delayed(_latency);

  _OutletMenu _outlet(int outletId) =>
      _outlets.putIfAbsent(outletId, () => _seed(outletId));

  /// The outlet and the index of the category holding [test].
  (_OutletMenu, int) _findCategory(bool Function(MenuCategory) test) {
    for (final outlet in _outlets.values) {
      final index = outlet.categories.indexWhere(test);
      if (index >= 0) return (outlet, index);
    }
    throw const ApiException('Не знайдено', statusCode: 404);
  }

  void _replaceProduct(
    int productId,
    MenuProduct Function(MenuProduct) change,
  ) {
    final (outlet, index) = _findCategory(
      (c) => c.products.any((p) => p.productId == productId),
    );
    final category = outlet.categories[index];
    outlet.categories[index] = category.copyWith(
      products: [
        for (final p in category.products)
          if (p.productId == productId) change(p) else p,
      ],
    );
  }

  void _replaceVariant(
    int variantId,
    MenuVariant Function(MenuVariant) change,
  ) {
    final (outlet, index) = _findCategory(
      (c) => c.products.any(
        (p) => p.variants.any((v) => v.variantId == variantId),
      ),
    );
    final category = outlet.categories[index];
    outlet.categories[index] = category.copyWith(
      products: [
        for (final p in category.products)
          p.copyWith(
            variants: [
              for (final v in p.variants)
                if (v.variantId == variantId) change(v) else v,
            ],
          ),
      ],
    );
  }

  List<T> _ordered<T>(List<T> items, List<int> ids, int Function(T) idOf) {
    final byId = {for (final item in items) idOf(item): item};
    return [for (final id in ids) ?byId.remove(id), ...byId.values];
  }

  String _dataUrl(MenuUpload file) {
    final extension = file.fileName.split('.').last.toLowerCase();
    final mime = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
    return UriData.fromBytes(file.bytes, mimeType: mime).toString();
  }

  @override
  Future<MenuTree> fetchMenu(int outletId) async {
    await _wait();
    final outlet = _outlet(outletId);
    return MenuTree(venue: outlet.venue, categories: [...outlet.categories]);
  }

  @override
  Future<void> updateCategory(MenuCategory category) async {
    await _wait();
    final (outlet, index) = _findCategory(
      (c) => c.categoryId == category.categoryId,
    );
    // Each outlet has its own menu page, so a category slug (its anchor)
    // only has to be unique within the outlet.
    final slugTaken = outlet.categories.any(
      (c) => c.categoryId != category.categoryId && c.slug == category.slug,
    );
    if (slugTaken) throw _conflict('Такий slug уже є в цій точці');
    outlet.categories[index] = outlet.categories[index].copyWith(
      name: category.name,
      description: category.description,
      slug: category.slug,
      isVisible: category.isVisible,
    );
  }

  @override
  Future<void> reorderCategories(int outletId, List<int> categoryIds) async {
    await _wait();
    final outlet = _outlet(outletId);
    final ordered = _ordered(
      outlet.categories,
      categoryIds,
      (c) => c.categoryId,
    );
    outlet.categories
      ..clear()
      ..addAll(ordered);
  }

  @override
  Future<void> updateProduct(MenuProduct product) async {
    await _wait();
    _replaceProduct(
      product.productId,
      (p) => p.copyWith(
        name: product.name,
        description: product.description,
        isHot: product.isHot,
        badges: product.badges,
        isVisible: product.isVisible,
      ),
    );
  }

  @override
  Future<void> reorderProducts(int categoryId, List<int> productIds) async {
    await _wait();
    final (outlet, index) = _findCategory((c) => c.categoryId == categoryId);
    final category = outlet.categories[index];
    outlet.categories[index] = category.copyWith(
      products: _ordered(category.products, productIds, (p) => p.productId),
    );
  }

  @override
  Future<void> updateVariant(MenuVariant variant) async {
    await _wait();
    _replaceVariant(
      variant.variantId,
      (v) => v.copyWith(
        name: variant.name,
        volume: variant.volume,
        isAvailable: variant.isAvailable,
      ),
    );
  }

  @override
  Future<void> reorderVariants(int productId, List<int> variantIds) async {
    await _wait();
    _replaceProduct(
      productId,
      (p) => p.copyWith(
        variants: _ordered(p.variants, variantIds, (v) => v.variantId),
      ),
    );
  }

  @override
  Future<void> setAvailability(int variantId, {required bool available}) async {
    await _wait();
    _replaceVariant(variantId, (v) => v.copyWith(isAvailable: available));
  }

  @override
  Future<String> uploadProductImage(int productId, MenuUpload file) async {
    await _wait();
    final url = _dataUrl(file);
    _replaceProduct(productId, (p) => p.copyWith(imageUrl: url));
    return url;
  }

  @override
  Future<void> deleteProductImage(int productId) async {
    await _wait();
    _replaceProduct(productId, (p) => p.copyWith(clearImage: true));
  }

  @override
  Future<void> updateVenue(int outletId, Venue venue) async {
    await _wait();
    final outlet = _outlet(outletId);
    final slug = venue.slug.isEmpty ? outlet.venue.slug : venue.slug;
    final slugTaken = _outlets.entries.any(
      (e) => e.key != outletId && e.value.venue.slug == slug,
    );
    if (slugTaken) throw _conflict('Такий шлях уже має інша точка');
    outlet.venue = _venue({
      ...venue.toJson(),
      'slug': slug,
    }, coverUrl: outlet.venue.coverUrl);
  }

  @override
  Future<String> uploadVenueCover(int outletId, MenuUpload file) async {
    await _wait();
    final outlet = _outlet(outletId);
    final url = _dataUrl(file);
    outlet.venue = _venue(outlet.venue.toJson(), coverUrl: url);
    return url;
  }

  @override
  Future<void> deleteVenueCover(int outletId) async {
    await _wait();
    final outlet = _outlet(outletId);
    outlet.venue = _venue(outlet.venue.toJson());
  }

  /// The mock box's menu domain, per the flat `<brand>.svoyakasa.com.ua`
  /// scheme.
  static const _domain = 'https://coffeebeans.svoyakasa.com.ua';

  /// The mock admin has three outlets (`AdminPanelApiMock`), so every menu
  /// lives under its slug.
  static const _multiOutlet = true;

  /// [json] plus the fields only the backend writes.
  static Venue _venue(Map<String, dynamic> json, {String? coverUrl}) {
    final slug = json['slug'] as String;
    return Venue.fromJson({
      ...json,
      'cover_url': coverUrl,
      'public_url': _multiOutlet ? '$_domain/$slug' : _domain,
      'multi_outlet': _multiOutlet,
    });
  }

  static ApiException _conflict(String message) =>
      ApiException(message, code: 'conflict', statusCode: 409);

  // ── Seed ──

  _OutletMenu _seed(int outletId) {
    MenuVariant variant(String name, String price, {String? volume}) =>
        MenuVariant(
          variantId: _nextId++,
          posName: name,
          price: Decimal.parse(price),
          volume: volume == null
              ? const LocalizedText()
              : LocalizedText({'uk': volume}),
        );

    List<MenuVariant> beans(String blend, String arabica, String volume) => [
      variant(
        'Купаж',
        blend,
        volume: volume,
      ).copyWith(name: const LocalizedText({'uk': 'Купаж', 'en': 'Blend'})),
      variant(
        'Арабіка',
        arabica,
        volume: volume,
      ).copyWith(name: const LocalizedText({'uk': 'Арабіка', 'en': 'Arabica'})),
    ];

    MenuProduct product(
      String posName,
      List<MenuVariant> variants, {
      Map<String, String> name = const {},
      String? description,
      bool hot = false,
      Set<MenuBadge> badges = const {},
    }) => MenuProduct(
      productId: _nextId++,
      posName: posName,
      name: LocalizedText(name),
      description: description == null
          ? const LocalizedText()
          : LocalizedText({'uk': description}),
      isHot: hot,
      badges: badges,
      variants: variants,
    );

    MenuCategory category(
      String posName,
      String slug,
      String en,
      List<MenuProduct> products,
    ) => MenuCategory(
      categoryId: _nextId++,
      posName: posName,
      name: LocalizedText({'en': en}),
      slug: slug,
      products: products,
    );

    final slug = switch (outletId) {
      1 => 'centr',
      2 => 'livyi-bereh',
      3 => 'odesa',
      _ => 'tochka-$outletId',
    };
    return _OutletMenu(
      venue: _venue(
        Venue(
          slug: slug,
          name: 'Coffee Beans',
          description: const LocalizedText({
            'uk': 'Кав’ярня спешелті-кави: еспресо, фільтр і свіжа випічка.',
            'en': 'Specialty coffee shop: espresso, filter and fresh pastries.',
          }),
          city: const LocalizedText({'uk': 'Луцьк', 'en': 'Lutsk'}),
          priceRange: '₴₴',
          openingHours: {
            for (final day in Weekday.values)
              day: day.index < 5
                  ? const DayHours(
                      closed: false,
                      opens: '08:00',
                      closes: '21:00',
                    )
                  : const DayHours(
                      closed: false,
                      opens: '09:00',
                      closes: '22:00',
                    ),
          },
          enabledLocales: const {MenuLocale.uk, MenuLocale.en},
        ).toJson(),
      ),
      categories: [
        category('Кава', 'coffee', 'Coffee', [
          product(
            'Еспресо',
            beans('45', '55', '30 мл'),
            name: {'en': 'Espresso'},
            hot: true,
          ),
          product(
            'Американо',
            beans('50', '60', '200 мл'),
            name: {'en': 'Americano'},
            hot: true,
          ),
          product(
            'Лате купаж',
            beans('65', '75', '350 мл'),
            name: {'uk': 'Лате', 'en': 'Latte'},
            description: 'Еспресо з молоком і ніжною пінкою.',
            hot: true,
            badges: {MenuBadge.popular},
          ),
          product(
            'Раф лаванда',
            [variant('Раф лаванда', '95', volume: '350 мл')],
            name: {'uk': 'Лавандовий раф', 'en': 'Lavender raf'},
            hot: true,
            badges: {MenuBadge.isNew, MenuBadge.seasonal},
          ),
        ]),
        category('Чай', 'tea', 'Tea', [
          product(
            'Чай чорний',
            [variant('Чай чорний', '45', volume: '400 мл')],
            name: {'en': 'Black tea'},
            hot: true,
          ),
          product(
            'Матча лате',
            [variant('Матча лате', '90', volume: '350 мл')],
            name: {'en': 'Matcha latte'},
            badges: {MenuBadge.vegan},
          ),
        ]),
        category('Випічка', 'pastry', 'Pastry', [
          product(
            'Круасан',
            [variant('Круасан', '55')],
            name: {'en': 'Croissant'},
          ),
          product(
            'Чізкейк',
            [variant('Чізкейк', '85').copyWith(isAvailable: false)],
            name: {'en': 'Cheesecake'},
          ),
        ]),
      ],
    );
  }
}

class _OutletMenu {
  _OutletMenu({required this.venue, required this.categories});

  Venue venue;
  final List<MenuCategory> categories;
}
