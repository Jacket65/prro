import 'package:decimal/decimal.dart';
import 'package:prro/core/utils/json.dart';

/// Wire models of the admin panel. Decoding is hand-written and tolerant, like
/// the rest of the app's API models: money and quantities arrive as decimal
/// strings and stay [Decimal], so no float drift reaches a form or a request.

List<Map<String, dynamic>> _maps(Object? value) => value is List
    ? value
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.cast<String, dynamic>())
          .toList()
    : const [];

Decimal? _nullableDecimal(Object? value) =>
    value == null ? null : parseDecimal(value);

class Outlet {
  const Outlet({required this.id, required this.name});

  factory Outlet.fromJson(Map<String, dynamic> json) =>
      Outlet(id: parseInt(json['id']), name: parseString(json['name']));

  final int id;
  final String name;
}

/// The backend roles. Only [manager] and [cashier] can be assigned through the
/// API; admins come from the seeder.
enum StaffRole {
  admin('Адміністратор'),
  manager('Менеджер'),
  cashier('Касир');

  const StaffRole(this.label);

  final String label;

  static StaffRole parse(Object? value) => switch (value) {
    'admin' => StaffRole.admin,
    'manager' => StaffRole.manager,
    _ => StaffRole.cashier,
  };
}

class StaffMember {
  const StaffMember({
    required this.id,
    required this.role,
    required this.firstName,
    required this.lastName,
    required this.login,
  });

  factory StaffMember.fromJson(Map<String, dynamic> json) => StaffMember(
    id: parseInt(json['id']),
    role: StaffRole.parse(json['role']),
    firstName: parseString(json['first_name']),
    lastName: parseString(json['last_name']),
    login: parseString(json['login']),
  );

  final int id;
  final StaffRole role;
  final String firstName;
  final String lastName;
  final String login;

  String get fullName {
    final name = '$firstName $lastName'.trim();
    return name.isEmpty ? login : name;
  }
}

class Category {
  const Category({required this.id, required this.name});

  factory Category.fromJson(Map<String, dynamic> json) =>
      Category(id: parseInt(json['id']), name: parseString(json['name']));

  final int id;
  final String name;
}

class Product {
  const Product({
    required this.id,
    required this.name,
    this.variants = const [],
  });

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: parseInt(json['id']),
    name: parseString(json['name']),
    variants: _maps(json['variants']).map(Variant.fromJson).toList(),
  );

  final int id;
  final String name;

  /// Filled only by the outlet-wide search; the category list omits it.
  final List<Variant> variants;
}

class Variant {
  const Variant({
    required this.id,
    required this.name,
    required this.price,
    this.unitName,
  });

  factory Variant.fromJson(Map<String, dynamic> json) {
    final unit = json['unit'];
    return Variant(
      id: parseInt(json['id']),
      name: parseString(json['name']),
      price: parseDecimal(json['price']),
      unitName: unit is Map ? parseString(unit['name']) : null,
    );
  }

  final int id;
  final String name;
  final Decimal price;

  /// The sale unit (шт/порц/кг); `null` means piece semantics.
  final String? unitName;
}

/// One recipe line: how much of an ingredient one unit of a variant uses.
class RecipeLine {
  const RecipeLine({
    required this.ingredientId,
    required this.quantity,
    this.ingredientName = '',
  });

  factory RecipeLine.fromJson(Map<String, dynamic> json) => RecipeLine(
    ingredientId: parseInt(json['ingredient_id']),
    ingredientName: parseString(json['ingredient_name']),
    quantity: parseDecimal(json['quantity']),
  );

  final int ingredientId;
  final String ingredientName;
  final Decimal quantity;

  Map<String, dynamic> toJson() => {
    'ingredient_id': ingredientId,
    'quantity': quantity.toString(),
  };
}

class Ingredient {
  const Ingredient({
    required this.id,
    required this.name,
    required this.unitId,
    required this.costPerUnit,
    required this.quantity,
    this.minStockAlert,
  });

  factory Ingredient.fromJson(Map<String, dynamic> json) => Ingredient(
    id: parseInt(json['id']),
    name: parseString(json['name']),
    unitId: parseInt(json['unit_id']),
    costPerUnit: parseDecimal(json['cost_per_unit']),
    quantity: parseDecimal(json['quantity']),
    minStockAlert: _nullableDecimal(json['min_stock_alert']),
  );

  final int id;
  final String name;
  final int unitId;
  final Decimal costPerUnit;
  final Decimal quantity;
  final Decimal? minStockAlert;

  /// Below the alert threshold, or already negative (stock may go negative by
  /// design: a sale is never blocked by a shortage).
  bool get isLow {
    final alert = minStockAlert;
    if (quantity < Decimal.zero) return true;
    return alert != null && quantity < alert;
  }
}

class Unit {
  const Unit({required this.id, required this.name});

  factory Unit.fromJson(Map<String, dynamic> json) =>
      Unit(id: parseInt(json['id']), name: parseString(json['name']));

  final int id;
  final String name;
}

enum SelectionType {
  single('Одна'),
  multi('Кілька');

  const SelectionType(this.label);

  final String label;

  static SelectionType parse(Object? value) =>
      value == 'multi' ? SelectionType.multi : SelectionType.single;
}

class OptionItem {
  const OptionItem({
    required this.id,
    required this.name,
    required this.priceDelta,
    required this.isDefault,
  });

  /// The outlet list sends `default_price_delta`; a variant's own options
  /// send the resolved `price_delta` (with its per-variant override applied).
  factory OptionItem.fromJson(Map<String, dynamic> json) => OptionItem(
    id: parseInt(json['option_id']),
    name: parseString(json['name']),
    priceDelta: parseDecimal(
      json['default_price_delta'] ?? json['price_delta'],
    ),
    isDefault: boolOrFalse(json['is_default']),
  );

  final int id;
  final String name;
  final Decimal priceDelta;
  final bool isDefault;
}

class OptionGroup {
  const OptionGroup({
    required this.id,
    required this.name,
    required this.selectionType,
    required this.isRequired,
    required this.options,
  });

  factory OptionGroup.fromJson(Map<String, dynamic> json) => OptionGroup(
    id: parseInt(json['group_id']),
    name: parseString(json['name']),
    selectionType: SelectionType.parse(json['selection_type']),
    isRequired: boolOrFalse(json['is_required']),
    options: _maps(json['options']).map(OptionItem.fromJson).toList(),
  );

  final int id;
  final String name;
  final SelectionType selectionType;
  final bool isRequired;
  final List<OptionItem> options;
}

/// A new option inside an option group being created.
class OptionDraft {
  const OptionDraft({
    required this.name,
    required this.priceDelta,
    required this.isDefault,
  });

  final String name;
  final Decimal priceDelta;
  final bool isDefault;

  Map<String, dynamic> toJson() => {
    'name': name,
    'default_price_delta': priceDelta.toString(),
    'is_default': isDefault,
  };
}

/// The outlet's shift as `GET /retail-outlets/:id/shift/current` returns it.
class CurrentShift {
  const CurrentShift({
    required this.id,
    required this.openedBy,
    required this.openedAt,
  });

  factory CurrentShift.fromJson(Map<String, dynamic> json) => CurrentShift(
    id: parseInt(json['id']),
    openedBy: parseInt(json['opened_by']),
    openedAt: parseLocalDateTime(json['opened_at']),
  );

  final int id;
  final int openedBy;
  final DateTime openedAt;
}
