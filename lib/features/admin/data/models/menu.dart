import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:prro/core/utils/json.dart';

/// Wire models of the menu module: the public menu's own data layered over
/// the till's catalog.
///
/// The till owns what is sold: categories, products, variants, their names
/// and prices. The menu only decorates them (translations, photo, badges,
/// order, visibility, the stop-list), keyed by the till's ids, so there is
/// nothing to sync. `pos_name` is the till's name; `name` holds the menu's
/// own translations, and an empty Ukrainian one falls back to `pos_name`.
///
/// Decoding is hand-written and tolerant, like `panel_models.dart`.

List<Map<String, dynamic>> _maps(Object? value) => value is List
    ? value
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.cast<String, dynamic>())
          .toList()
    : const [];

String? _nullableText(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

double? _nullableDouble(Object? value) => switch (value) {
  final num n => n.toDouble(),
  final String s => double.tryParse(s),
  _ => null,
};

/// The menu's languages. Ukrainian is the default: always on, and the
/// fallback for an empty translation.
enum MenuLocale {
  uk('UA', 'Українська'),
  en('EN', 'English'),
  ru('RU', 'Русский');

  const MenuLocale(this.short, this.label);

  final String short;
  final String label;

  bool get isDefault => this == MenuLocale.uk;

  static MenuLocale? parse(Object? value) =>
      values.where((l) => l.name == value).firstOrNull;
}

/// One text in the menu's languages. An empty translation is simply absent.
class LocalizedText {
  const LocalizedText([this._values = const {}]);

  factory LocalizedText.fromJson(Object? json) {
    if (json is! Map) return const LocalizedText();
    final values = <String, String>{};
    for (final MapEntry(:key, :value) in json.entries) {
      final text = _nullableText(value);
      if (MenuLocale.parse(key) != null && text != null) {
        values[key as String] = text;
      }
    }
    return LocalizedText(values);
  }

  final Map<String, String> _values;

  String of(MenuLocale locale) => _values[locale.name] ?? '';

  bool has(MenuLocale locale) => _values.containsKey(locale.name);

  LocalizedText withValue(MenuLocale locale, String value) {
    final next = {..._values};
    final text = value.trim();
    if (text.isEmpty) {
      next.remove(locale.name);
    } else {
      next[locale.name] = text;
    }
    return LocalizedText(next);
  }

  Map<String, String> toJson() => {..._values};
}

enum MenuBadge {
  isNew('new', 'Новинка'),
  seasonal('seasonal', 'Сезонне'),
  vegan('vegan', 'Веган'),
  popular('popular', 'Популярне');

  const MenuBadge(this.wire, this.label);

  final String wire;
  final String label;

  static Set<MenuBadge> parseAll(Object? value) => {
    if (value is List)
      for (final item in value) ...values.where((b) => b.wire == item),
  };
}

/// A sellable variant as the menu shows it. Price and existence belong to the
/// till; the menu adds a translated label, a volume and the stop-list flag.
class MenuVariant {
  const MenuVariant({
    required this.variantId,
    required this.posName,
    required this.price,
    this.name = const LocalizedText(),
    this.volume = const LocalizedText(),
    this.isAvailable = true,
  });

  factory MenuVariant.fromJson(Map<String, dynamic> json) => MenuVariant(
    variantId: parseInt(json['variant_id']),
    posName: parseString(json['pos_name']),
    price: parseDecimal(json['price']),
    name: LocalizedText.fromJson(json['name']),
    volume: LocalizedText.fromJson(json['volume']),
    isAvailable: json['is_available'] != false,
  );

  final int variantId;
  final String posName;
  final Decimal price;
  final LocalizedText name;
  final LocalizedText volume;

  /// `false` puts the variant on the stop-list: shown muted, "немає".
  final bool isAvailable;

  /// The Ukrainian label, or the till's name when the menu has none.
  String get label {
    final own = name.of(MenuLocale.uk);
    return own.isEmpty ? posName : own;
  }

  MenuVariant copyWith({
    LocalizedText? name,
    LocalizedText? volume,
    bool? isAvailable,
  }) => MenuVariant(
    variantId: variantId,
    posName: posName,
    price: price,
    name: name ?? this.name,
    volume: volume ?? this.volume,
    isAvailable: isAvailable ?? this.isAvailable,
  );

  /// `PUT /menu/variants/{id}`.
  Map<String, dynamic> toJson() => {
    'name': name.toJson(),
    'volume': volume.toJson(),
    'is_available': isAvailable,
  };
}

class MenuProduct {
  const MenuProduct({
    required this.productId,
    required this.posName,
    this.name = const LocalizedText(),
    this.description = const LocalizedText(),
    this.imageUrl,
    this.isHot = false,
    this.badges = const {},
    this.isVisible = true,
    this.variants = const [],
  });

  factory MenuProduct.fromJson(Map<String, dynamic> json) => MenuProduct(
    productId: parseInt(json['product_id']),
    posName: parseString(json['pos_name']),
    name: LocalizedText.fromJson(json['name']),
    description: LocalizedText.fromJson(json['description']),
    imageUrl: _nullableText(json['image_url']),
    isHot: boolOrFalse(json['is_hot']),
    badges: MenuBadge.parseAll(json['badges']),
    isVisible: json['is_visible'] != false,
    variants: _maps(json['variants']).map(MenuVariant.fromJson).toList(),
  );

  final int productId;
  final String posName;
  final LocalizedText name;
  final LocalizedText description;

  /// An absolute URL of the original photo, or `null`.
  final String? imageUrl;

  /// Served hot or warm: a flame next to the name.
  final bool isHot;
  final Set<MenuBadge> badges;

  /// `false` hides the product from the menu entirely.
  final bool isVisible;

  /// In menu order.
  final List<MenuVariant> variants;

  String get title {
    final own = name.of(MenuLocale.uk);
    return own.isEmpty ? posName : own;
  }

  int get availableCount => variants.where((v) => v.isAvailable).length;

  MenuProduct copyWith({
    LocalizedText? name,
    LocalizedText? description,
    String? imageUrl,
    bool clearImage = false,
    bool? isHot,
    Set<MenuBadge>? badges,
    bool? isVisible,
    List<MenuVariant>? variants,
  }) => MenuProduct(
    productId: productId,
    posName: posName,
    name: name ?? this.name,
    description: description ?? this.description,
    imageUrl: clearImage ? null : (imageUrl ?? this.imageUrl),
    isHot: isHot ?? this.isHot,
    badges: badges ?? this.badges,
    isVisible: isVisible ?? this.isVisible,
    variants: variants ?? this.variants,
  );

  /// `PUT /menu/products/{id}`. The photo has its own route.
  Map<String, dynamic> toJson() => {
    'name': name.toJson(),
    'description': description.toJson(),
    'is_hot': isHot,
    'badges': [
      for (final badge in MenuBadge.values)
        if (badges.contains(badge)) badge.wire,
    ],
    'is_visible': isVisible,
  };
}

class MenuCategory {
  const MenuCategory({
    required this.categoryId,
    required this.posName,
    this.name = const LocalizedText(),
    this.description = const LocalizedText(),
    this.slug = '',
    this.isVisible = true,
    this.products = const [],
  });

  factory MenuCategory.fromJson(Map<String, dynamic> json) => MenuCategory(
    categoryId: parseInt(json['category_id']),
    posName: parseString(json['pos_name']),
    name: LocalizedText.fromJson(json['name']),
    description: LocalizedText.fromJson(json['description']),
    slug: parseString(json['slug']),
    isVisible: json['is_visible'] != false,
    products: _maps(json['products']).map(MenuProduct.fromJson).toList(),
  );

  final int categoryId;
  final String posName;
  final LocalizedText name;
  final LocalizedText description;

  /// The `#anchor` of the category on the public page.
  final String slug;
  final bool isVisible;

  /// In menu order.
  final List<MenuProduct> products;

  String get title {
    final own = name.of(MenuLocale.uk);
    return own.isEmpty ? posName : own;
  }

  MenuCategory copyWith({
    LocalizedText? name,
    LocalizedText? description,
    String? slug,
    bool? isVisible,
    List<MenuProduct>? products,
  }) => MenuCategory(
    categoryId: categoryId,
    posName: posName,
    name: name ?? this.name,
    description: description ?? this.description,
    slug: slug ?? this.slug,
    isVisible: isVisible ?? this.isVisible,
    products: products ?? this.products,
  );

  /// `PUT /menu/categories/{id}`.
  Map<String, dynamic> toJson() => {
    'name': name.toJson(),
    'description': description.toJson(),
    'slug': slug,
    'is_visible': isVisible,
  };
}

enum Weekday {
  monday('Понеділок'),
  tuesday('Вівторок'),
  wednesday('Середа'),
  thursday('Четвер'),
  friday('П’ятниця'),
  saturday('Субота'),
  sunday('Неділя');

  const Weekday(this.label);

  final String label;
}

/// One day of the opening hours; the times are `HH:mm`, `null` on a day off.
class DayHours {
  const DayHours({required this.closed, this.opens, this.closes});

  factory DayHours.fromJson(Object? json) {
    if (json is! Map) return const DayHours(closed: true);
    final closed = json['closed'] == true;
    return DayHours(
      closed: closed,
      opens: closed ? null : _nullableText(json['opens']),
      closes: closed ? null : _nullableText(json['closes']),
    );
  }

  final bool closed;
  final String? opens;
  final String? closes;

  Map<String, dynamic> toJson() => {
    'closed': closed,
    'opens': closed ? null : opens,
    'closes': closed ? null : closes,
  };
}

/// The outlet as the public menu presents it.
class Venue {
  const Venue({
    required this.slug,
    required this.name,
    this.description = const LocalizedText(),
    this.street = const LocalizedText(),
    this.city = const LocalizedText(),
    this.postalCode,
    this.latitude,
    this.longitude,
    this.phone,
    this.instagramUrl,
    this.googleMapsUrl,
    this.googleReviewUrl,
    this.priceRange,
    this.openingHours = const {},
    this.enabledLocales = const {},
    this.wifiSsid,
    this.wifiPassword,
    this.googleSiteVerification,
    this.coverUrl,
    this.publicUrl,
    this.multiOutlet = false,
  });

  factory Venue.fromJson(Map<String, dynamic> json) {
    final hours = json['opening_hours'];
    return Venue(
      slug: parseString(json['slug']),
      name: parseString(json['name']),
      description: LocalizedText.fromJson(json['description']),
      street: LocalizedText.fromJson(json['street']),
      city: LocalizedText.fromJson(json['city']),
      postalCode: _nullableText(json['postal_code']),
      latitude: _nullableDouble(json['latitude']),
      longitude: _nullableDouble(json['longitude']),
      phone: _nullableText(json['phone']),
      instagramUrl: _nullableText(json['instagram_url']),
      googleMapsUrl: _nullableText(json['google_maps_url']),
      googleReviewUrl: _nullableText(json['google_review_url']),
      priceRange: _nullableText(json['price_range']),
      openingHours: {
        for (final day in Weekday.values)
          day: DayHours.fromJson(hours is Map ? hours[day.name] : null),
      },
      enabledLocales: {
        MenuLocale.uk,
        if (json['enabled_locales'] case final List<dynamic> list)
          for (final code in list) ?MenuLocale.parse(code),
      },
      wifiSsid: _nullableText(json['wifi_ssid']),
      wifiPassword: _nullableText(json['wifi_password']),
      googleSiteVerification: _nullableText(json['google_site_verification']),
      coverUrl: _nullableText(json['cover_url']),
      publicUrl: _nullableText(json['public_url']),
      multiOutlet: boolOrFalse(json['multi_outlet']),
    );
  }

  /// The outlet's path on the box's menu domain
  /// (`<brand>.svoyakasa.com.ua/<slug>`). Required for every outlet, so it
  /// always exists; it is only in the address while [multiOutlet] is true.
  final String slug;
  final String name;
  final LocalizedText description;
  final LocalizedText street;
  final LocalizedText city;
  final String? postalCode;
  final double? latitude;
  final double? longitude;
  final String? phone;
  final String? instagramUrl;
  final String? googleMapsUrl;
  final String? googleReviewUrl;

  /// schema.org `priceRange`, e.g. `₴₴`.
  final String? priceRange;
  final Map<Weekday, DayHours> openingHours;

  /// Always contains [MenuLocale.uk].
  final Set<MenuLocale> enabledLocales;
  final String? wifiSsid;
  final String? wifiPassword;
  final String? googleSiteVerification;

  /// The Open Graph cover; it has its own upload route.
  final String? coverUrl;

  /// The public menu's address, built by the backend from the box's domain:
  /// the bare domain for a single outlet, `/<slug>` added when there are
  /// several. Read-only.
  final String? publicUrl;

  /// The box has more than one outlet, so the domain's root lists them and
  /// each menu lives under its [slug]. Read-only.
  final bool multiOutlet;

  DayHours hoursOf(Weekday day) =>
      openingHours[day] ?? const DayHours(closed: true);

  /// `PUT /retail-outlets/{id}/menu/venue`. The cover, the public URL and
  /// [multiOutlet] are not part of it.
  Map<String, dynamic> toJson() => {
    'slug': slug,
    'name': name,
    'description': description.toJson(),
    'street': street.toJson(),
    'city': city.toJson(),
    'postal_code': postalCode,
    'latitude': latitude,
    'longitude': longitude,
    'phone': phone,
    'instagram_url': instagramUrl,
    'google_maps_url': googleMapsUrl,
    'google_review_url': googleReviewUrl,
    'price_range': priceRange,
    'opening_hours': {
      for (final day in Weekday.values) day.name: hoursOf(day).toJson(),
    },
    'enabled_locales': [
      for (final locale in MenuLocale.values)
        if (!locale.isDefault && enabledLocales.contains(locale)) locale.name,
    ],
    'wifi_ssid': wifiSsid,
    'wifi_password': wifiPassword,
    'google_site_verification': googleSiteVerification,
  };
}

/// `GET /retail-outlets/{id}/menu`: the venue plus the whole catalog with its
/// menu data, in menu order.
class MenuTree {
  const MenuTree({required this.venue, required this.categories});

  factory MenuTree.fromJson(Map<String, dynamic> json) => MenuTree(
    venue: Venue.fromJson(
      (json['venue'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    categories: _maps(json['categories']).map(MenuCategory.fromJson).toList(),
  );

  final Venue venue;
  final List<MenuCategory> categories;
}

/// A picked image on its way to the backend.
class MenuUpload {
  const MenuUpload({required this.fileName, required this.bytes});

  final String fileName;
  final Uint8List bytes;
}
