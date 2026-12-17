import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:injectable/injectable.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';

/// The admin panel's backend in memory, so every panel screen can be clicked
/// through with `BACKEND_TYPE=mock`. Each outlet gets its own copy of the
/// seed on first read; the catalog matches `MenuRepositoryMock`, so the menu
/// screens and the catalog show the same drinks.
@Environment('mock')
@Singleton(as: AdminPanelApi)
class AdminPanelApiMock implements AdminPanelApi {
  static const _latency = Duration(milliseconds: 200);

  final List<Outlet> _outlets = [
    const Outlet(id: 1, name: "Кав'ярня Grains World — Центр"),
    const Outlet(id: 2, name: "Кав'ярня Grains World — Лівий берег"),
    const Outlet(id: 3, name: "Кав'ярня Grains World — Одеса"),
  ];
  final Map<int, _Store> _stores = {};
  int _nextId = 1000;

  static const _units = [
    Unit(id: 1, name: 'г'),
    Unit(id: 2, name: 'мл'),
    Unit(id: 3, name: 'шт'),
    Unit(id: 4, name: 'кг'),
    Unit(id: 5, name: 'л'),
  ];

  Future<void> _wait() => Future<void>.delayed(_latency);

  _Store _store(int outletId) {
    if (!_outlets.any((o) => o.id == outletId)) {
      throw const ApiException('Точку не знайдено', statusCode: 404);
    }
    return _stores.putIfAbsent(outletId, () => _seed(outletId));
  }

  /// Finds the outlet store that holds [test]; ids are unique across outlets.
  _Store _storeWhere(bool Function(_Store) test) => _stores.values.firstWhere(
    test,
    orElse: () => throw const ApiException('Не знайдено', statusCode: 404),
  );

  _Category _category(int id) {
    final store = _storeWhere((s) => s.categories.any((c) => c.id == id));
    return store.categories.firstWhere((c) => c.id == id);
  }

  (_Store, _Product) _product(int id) {
    final store = _storeWhere(
      (s) => s.categories.any((c) => c.products.any((p) => p.id == id)),
    );
    final product = store.categories
        .expand((c) => c.products)
        .firstWhere((p) => p.id == id);
    return (store, product);
  }

  (_Store, _Variant) _variant(int id) {
    final store = _storeWhere((s) => s.variants.any((v) => v.id == id));
    return (store, store.variants.firstWhere((v) => v.id == id));
  }

  static ApiException _conflict(String message) =>
      ApiException(message, code: 'conflict', statusCode: 409);

  // ── Outlets ──

  @override
  Future<List<Outlet>> outlets() async {
    await _wait();
    return [..._outlets];
  }

  @override
  Future<void> createOutlet(String name) async {
    await _wait();
    _outlets.add(Outlet(id: _nextId++, name: name));
  }

  @override
  Future<void> renameOutlet(int id, String name) async {
    await _wait();
    final index = _outlets.indexWhere((o) => o.id == id);
    _outlets[index] = Outlet(id: id, name: name);
  }

  @override
  Future<void> deleteOutlet(int id) async {
    await _wait();
    _outlets.removeWhere((o) => o.id == id);
    _stores.remove(id);
  }

  // ── Staff ──

  @override
  Future<List<StaffMember>> staff(int outletId) async {
    await _wait();
    return [..._store(outletId).staff];
  }

  bool _loginTaken(String login, {int? except}) => _stores.values
      .expand((s) => s.staff)
      .any((m) => m.login == login && m.id != except);

  @override
  Future<void> createStaff(
    int outletId, {
    required String firstName,
    required String lastName,
    required String login,
    required StaffRole role,
    required String password,
  }) async {
    await _wait();
    if (_loginTaken(login)) throw _conflict('Логін уже зайнятий');
    _store(outletId).staff.add(
      StaffMember(
        id: _nextId++,
        role: role,
        firstName: firstName,
        lastName: lastName,
        login: login,
      ),
    );
  }

  @override
  Future<void> updateStaff(
    int outletId,
    int userId, {
    required String firstName,
    required String lastName,
    required String login,
    StaffRole? role,
    String password = '',
  }) async {
    await _wait();
    if (_loginTaken(login, except: userId)) {
      throw _conflict('Логін уже зайнятий');
    }
    final staff = _store(outletId).staff;
    final index = staff.indexWhere((m) => m.id == userId);
    staff[index] = StaffMember(
      id: userId,
      role: role ?? staff[index].role,
      firstName: firstName,
      lastName: lastName,
      login: login,
    );
  }

  @override
  Future<void> deleteStaff(int outletId, int userId) async {
    await _wait();
    _store(outletId).staff.removeWhere((m) => m.id == userId);
  }

  // ── Catalog: categories and products ──

  @override
  Future<List<Category>> categories(int outletId) async {
    await _wait();
    return [
      for (final c in _store(outletId).categories)
        Category(id: c.id, name: c.name),
    ];
  }

  @override
  Future<void> createCategory(int outletId, String name) async {
    await _wait();
    _store(outletId).categories.add(_Category(_nextId++, name));
  }

  @override
  Future<void> renameCategory(int id, String name) async {
    await _wait();
    _category(id).name = name;
  }

  @override
  Future<void> deleteCategory(int id) async {
    await _wait();
    final store = _storeWhere((s) => s.categories.any((c) => c.id == id));
    if (_category(id).products.isNotEmpty) {
      throw _conflict('У категорії є товари');
    }
    store.categories.removeWhere((c) => c.id == id);
  }

  @override
  Future<List<Product>> products(int categoryId) async {
    await _wait();
    return [
      for (final p in _category(categoryId).products)
        Product(id: p.id, name: p.name),
    ];
  }

  @override
  Future<List<Product>> searchProducts(int outletId, String query) async {
    await _wait();
    final store = _store(outletId);
    final q = query.trim().toLowerCase();
    return [
      for (final p in store.categories.expand((c) => c.products))
        if (p.name.toLowerCase().contains(q))
          Product(
            id: p.id,
            name: p.name,
            variants: [for (final v in store.variantsOf(p.id)) v.toVariant()],
          ),
    ];
  }

  @override
  Future<void> createProduct(int categoryId, String name) async {
    await _wait();
    _category(categoryId).products.add(_Product(_nextId++, name));
  }

  @override
  Future<void> renameProduct(int id, String name) async {
    await _wait();
    _product(id).$2.name = name;
  }

  @override
  Future<void> deleteProduct(int id) async {
    await _wait();
    final (store, product) = _product(id);
    for (final c in store.categories) {
      c.products.remove(product);
    }
    store.variants.removeWhere((v) => v.productId == id);
  }

  // ── Catalog: variants, recipes, options ──

  @override
  Future<List<Variant>> variants(int productId) async {
    await _wait();
    final (store, _) = _product(productId);
    return [for (final v in store.variantsOf(productId)) v.toVariant()];
  }

  @override
  Future<void> createVariant(
    int productId, {
    required String name,
    required Decimal price,
    required List<RecipeLine> recipe,
  }) async {
    await _wait();
    final (store, _) = _product(productId);
    store.variants.add(
      _Variant(
        id: _nextId++,
        productId: productId,
        name: name,
        price: price,
        recipe: {for (final l in recipe) l.ingredientId: l.quantity},
      ),
    );
  }

  @override
  Future<List<RecipeLine>> recipe(int variantId) async {
    await _wait();
    final (store, variant) = _variant(variantId);
    return [
      for (final MapEntry(key: id, value: qty) in variant.recipe.entries)
        RecipeLine(
          ingredientId: id,
          quantity: qty,
          ingredientName: store.ingredients.firstWhere((i) => i.id == id).name,
        ),
    ];
  }

  @override
  Future<void> replaceRecipe(int variantId, List<RecipeLine> lines) async {
    await _wait();
    _variant(variantId).$2.recipe = {
      for (final l in lines) l.ingredientId: l.quantity,
    };
  }

  @override
  Future<List<OptionGroup>> variantOptions(int variantId) async {
    await _wait();
    final (store, variant) = _variant(variantId);
    return [
      for (final g in store.groups)
        if (variant.groupIds.contains(g.id))
          OptionGroup(
            id: g.id,
            name: g.name,
            selectionType: g.selectionType,
            isRequired: g.isRequired,
            options: g.options,
          ),
    ];
  }

  @override
  Future<void> attachOptionGroups(int variantId, List<int> groupIds) async {
    await _wait();
    _variant(variantId).$2.groupIds.addAll(groupIds);
  }

  @override
  Future<List<OptionGroup>> optionGroups(int outletId) async {
    await _wait();
    return [..._store(outletId).groups];
  }

  @override
  Future<void> createOptionGroup(
    int outletId, {
    required String name,
    required SelectionType selectionType,
    required bool isRequired,
    required List<OptionDraft> options,
  }) async {
    await _wait();
    _store(outletId).groups.add(
      OptionGroup(
        id: _nextId++,
        name: name,
        selectionType: selectionType,
        isRequired: isRequired,
        options: [
          for (final o in options)
            OptionItem(
              id: _nextId++,
              name: o.name,
              priceDelta: o.priceDelta,
              isDefault: o.isDefault,
            ),
        ],
      ),
    );
  }

  // ── Stock ──

  @override
  Future<List<Ingredient>> ingredients(int outletId) async {
    await _wait();
    return [..._store(outletId).ingredients];
  }

  @override
  Future<List<Unit>> units() async {
    await _wait();
    return _units;
  }

  @override
  Future<void> createIngredient(
    int outletId, {
    required String name,
    required int unitId,
    required Decimal costPerUnit,
    required Decimal quantity,
    Decimal? minStockAlert,
  }) async {
    await _wait();
    _store(outletId).ingredients.add(
      Ingredient(
        id: _nextId++,
        name: name,
        unitId: unitId,
        costPerUnit: costPerUnit,
        quantity: quantity,
        minStockAlert: minStockAlert,
      ),
    );
  }

  @override
  Future<void> updateIngredient(
    int id, {
    required String name,
    required int unitId,
    required Decimal costPerUnit,
    Decimal? minStockAlert,
  }) async {
    await _wait();
    _storeWhere((s) => s.ingredients.any((i) => i.id == id)).updateIngredient(
      id,
      (old) => Ingredient(
        id: id,
        name: name,
        unitId: unitId,
        costPerUnit: costPerUnit,
        quantity: old.quantity,
        minStockAlert: minStockAlert,
      ),
    );
  }

  @override
  Future<void> deleteIngredient(int id) async {
    await _wait();
    final store = _storeWhere((s) => s.ingredients.any((i) => i.id == id));
    if (store.variants.any((v) => v.recipe.containsKey(id))) {
      throw _conflict('Інгредієнт використовується в рецептах');
    }
    store.ingredients.removeWhere((i) => i.id == id);
  }

  @override
  Future<void> receiveStock(
    int outletId,
    List<RecipeLine> items, {
    String note = '',
  }) async {
    await _wait();
    final store = _store(outletId);
    for (final item in items) {
      store.updateIngredient(
        item.ingredientId,
        (old) => Ingredient(
          id: old.id,
          name: old.name,
          unitId: old.unitId,
          costPerUnit: old.costPerUnit,
          quantity: old.quantity + item.quantity,
          minStockAlert: old.minStockAlert,
        ),
      );
    }
  }

  // ── Shifts ──

  /// Outlet 1 has a shift open since this morning, like the shift history
  /// mock; the others are closed.
  @override
  Future<CurrentShift?> currentShift(int outletId) async {
    await _wait();
    if (outletId != 1) return null;
    final now = DateTime.now();
    final morning = DateTime(now.year, now.month, now.day, 8);
    return CurrentShift(
      id: 1003,
      openedBy: 1,
      openedAt: morning.isAfter(now)
          ? now.subtract(const Duration(hours: 1))
          : morning,
    );
  }

  // ── Seed ──

  _Store _seed(int outletId) {
    final store = _Store();

    Ingredient ingredient(
      String name,
      int unitId,
      String cost,
      String quantity, [
      String? alert,
    ]) {
      final item = Ingredient(
        id: _nextId++,
        name: name,
        unitId: unitId,
        costPerUnit: Decimal.parse(cost),
        quantity: Decimal.parse(quantity),
        minStockAlert: alert == null ? null : Decimal.parse(alert),
      );
      store.ingredients.add(item);
      return item;
    }

    final beansBlend = ingredient('Кава купаж', 1, '0.72', '3200', '1000');
    final beansArabica = ingredient('Кава арабіка', 1, '1.15', '850', '1000');
    final milk = ingredient('Молоко 2,5%', 2, '0.042', '9400', '3000');
    final oatMilk = ingredient('Молоко вівсяне', 2, '0.11', '1800', '1000');
    final cream = ingredient('Вершки 10%', 2, '0.09', '600', '1000');
    final lavender = ingredient('Сироп лаванда', 2, '0.55', '420', '200');
    ingredient('Сироп ваніль', 2, '0.5', '130', '200');
    final blackTea = ingredient('Чай чорний', 1, '0.9', '480', '150');
    final matcha = ingredient('Матча', 1, '4.2', '-6', '50');
    final croissant = ingredient('Круасан', 3, '24', '14', '6');
    final cheesecake = ingredient('Чізкейк', 3, '41', '0', '3');
    final cup = ingredient('Стакан 350 мл', 3, '2.3', '520', '200');
    ingredient('Цукор', 1, '0.035', '4200');

    final milkGroup = OptionGroup(
      id: _nextId++,
      name: 'Молоко',
      selectionType: SelectionType.single,
      isRequired: false,
      options: [
        OptionItem(
          id: _nextId++,
          name: 'Звичайне',
          priceDelta: Decimal.zero,
          isDefault: true,
        ),
        OptionItem(
          id: _nextId++,
          name: 'Вівсяне',
          priceDelta: Decimal.fromInt(25),
          isDefault: false,
        ),
        OptionItem(
          id: _nextId++,
          name: 'Безлактозне',
          priceDelta: Decimal.fromInt(20),
          isDefault: false,
        ),
      ],
    );
    final syrupGroup = OptionGroup(
      id: _nextId++,
      name: 'Сироп',
      selectionType: SelectionType.multi,
      isRequired: false,
      options: [
        OptionItem(
          id: _nextId++,
          name: 'Ваніль',
          priceDelta: Decimal.fromInt(15),
          isDefault: false,
        ),
        OptionItem(
          id: _nextId++,
          name: 'Карамель',
          priceDelta: Decimal.fromInt(15),
          isDefault: false,
        ),
        OptionItem(
          id: _nextId++,
          name: 'Лаванда',
          priceDelta: Decimal.fromInt(20),
          isDefault: false,
        ),
      ],
    );
    store.groups.addAll([milkGroup, syrupGroup]);

    _Category category(String name) {
      final c = _Category(_nextId++, name);
      store.categories.add(c);
      return c;
    }

    void product(
      _Category category,
      String name,
      List<(String, String, Map<Ingredient, String>)> variants, {
      List<OptionGroup> groups = const [],
    }) {
      final p = _Product(_nextId++, name);
      category.products.add(p);
      for (final (variantName, price, recipe) in variants) {
        store.variants.add(
          _Variant(
            id: _nextId++,
            productId: p.id,
            name: variantName,
            price: Decimal.parse(price),
            recipe: {
              for (final MapEntry(key: i, value: q) in recipe.entries)
                i.id: Decimal.parse(q),
            },
            groupIds: {for (final g in groups) g.id},
          ),
        );
      }
    }

    List<(String, String, Map<Ingredient, String>)> beans(
      String blend,
      String arabica,
      Map<Ingredient, String> extra,
    ) => [
      ('Купаж', blend, {beansBlend: '18', ...extra}),
      ('Арабіка', arabica, {beansArabica: '18', ...extra}),
    ];

    final coffee = category('Кава');
    product(coffee, 'Еспресо', beans('45', '55', const {}));
    product(coffee, 'Американо', beans('50', '60', {cup: '1'}));
    product(
      coffee,
      'Лате купаж',
      beans('65', '75', {milk: '250', cup: '1'}),
      groups: [milkGroup, syrupGroup],
    );
    product(
      coffee,
      'Раф лаванда',
      [
        (
          'Раф лаванда',
          '95',
          {beansBlend: '18', cream: '200', lavender: '20', cup: '1'},
        ),
      ],
      groups: [syrupGroup],
    );

    final tea = category('Чай');
    product(tea, 'Чай чорний', [
      ('Чай чорний', '45', {blackTea: '5', cup: '1'}),
    ]);
    product(
      tea,
      'Матча лате',
      [
        ('Матча лате', '90', {matcha: '4', oatMilk: '250', cup: '1'}),
      ],
      groups: [milkGroup],
    );

    final pastry = category('Випічка');
    product(pastry, 'Круасан', [
      ('Круасан', '55', {croissant: '1'}),
    ]);
    product(pastry, 'Чізкейк', [
      ('Чізкейк', '85', {cheesecake: '1'}),
    ]);

    store.staff.addAll([
      StaffMember(
        id: _nextId++,
        role: StaffRole.manager,
        firstName: 'Марія',
        lastName: 'Менеджер',
        login: 'manager$outletId',
      ),
      StaffMember(
        id: _nextId++,
        role: StaffRole.cashier,
        firstName: 'Олена',
        lastName: 'Касир',
        login: 'cashier$outletId',
      ),
      StaffMember(
        id: _nextId++,
        role: StaffRole.cashier,
        firstName: 'Андрій',
        lastName: 'Бариста',
        login: 'barista$outletId',
      ),
    ]);
    return store;
  }
}

class _Store {
  final List<StaffMember> staff = [];
  final List<_Category> categories = [];
  final List<_Variant> variants = [];
  final List<OptionGroup> groups = [];
  final List<Ingredient> ingredients = [];

  Iterable<_Variant> variantsOf(int productId) =>
      variants.where((v) => v.productId == productId);

  void updateIngredient(int id, Ingredient Function(Ingredient) change) {
    final index = ingredients.indexWhere((i) => i.id == id);
    if (index < 0) {
      throw const ApiException('Інгредієнт не знайдено', statusCode: 404);
    }
    ingredients[index] = change(ingredients[index]);
  }
}

class _Category {
  _Category(this.id, this.name);

  final int id;
  String name;
  final List<_Product> products = [];
}

class _Product {
  _Product(this.id, this.name);

  final int id;
  String name;
}

class _Variant {
  _Variant({
    required this.id,
    required this.productId,
    required this.name,
    required this.price,
    required this.recipe,
    Set<int>? groupIds,
  }) : groupIds = groupIds ?? {};

  final int id;
  final int productId;
  final String name;
  final Decimal price;
  Map<int, Decimal> recipe;
  final Set<int> groupIds;

  Variant toVariant() => Variant(id: id, name: name, price: price);
}
