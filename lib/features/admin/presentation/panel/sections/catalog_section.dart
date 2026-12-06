import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/catalog_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// The catalog as three columns: categories → products → variants. A search
/// box above the products looks across the whole outlet.
class CatalogSection extends StatefulWidget {
  const CatalogSection({required this.outlet, super.key});

  final Outlet outlet;

  @override
  State<CatalogSection> createState() => _CatalogSectionState();
}

class _CatalogSectionState extends State<CatalogSection> {
  late final AdminPanelApi _api = context.read<AdminPanelApi>();
  final _search = TextEditingController();
  Timer? _debounce;

  late Future<List<Category>> _categories = _api.categories(widget.outlet.id);
  Category? _category;
  Future<List<Product>>? _products;
  Product? _product;
  Future<List<Variant>>? _variants;

  /// One column at a time (portrait tablet): the deepest pick decides which.
  bool _single = false;

  /// In single-column mode the search lives on the products column, so it
  /// has to be opened from the categories column explicitly.
  bool _searchOpen = false;

  int get _outletId => widget.outlet.id;
  bool get _searching => _search.text.trim().isNotEmpty;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _reloadCategories() =>
      setState(() => _categories = _api.categories(_outletId));

  void _reloadProducts() => setState(() {
    final query = _search.text.trim();
    final category = _category;
    _products = query.isNotEmpty
        ? _api.searchProducts(_outletId, query)
        : category == null
        ? null
        : _api.products(category.id);
  });

  void _reloadVariants() => setState(() {
    final product = _product;
    _variants = product == null ? null : _api.variants(product.id);
  });

  void _pickCategory(Category category) {
    _search.clear();
    _category = category;
    _product = null;
    _variants = null;
    _reloadProducts();
  }

  void _pickProduct(Product product) {
    _product = product;
    _reloadVariants();
  }

  void _backToCategories() => setState(() {
    _search.clear();
    _searchOpen = false;
    _category = null;
    _products = null;
    _product = null;
    _variants = null;
  });

  void _backToProducts() => setState(() {
    _product = null;
    _variants = null;
  });

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _reloadProducts);
  }

  // ── Categories ──
  Future<void> _createCategory() async {
    final name = await askName(context, title: 'Нова категорія');
    if (name == null || !mounted) return;
    final ok = await runAction(
      context,
      () => _api.createCategory(_outletId, name),
      success: 'Категорію створено',
    );
    if (ok) _reloadCategories();
  }

  Future<void> _renameCategory(Category category) async {
    final name = await askName(
      context,
      title: 'Перейменувати категорію',
      initial: category.name,
    );
    if (name == null || !mounted) return;
    final ok = await runAction(
      context,
      () => _api.renameCategory(category.id, name),
    );
    if (ok) _reloadCategories();
  }

  Future<void> _deleteCategory(Category category) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Видалити категорію?',
      message: 'Категорію «${category.name}» буде видалено.',
    );
    if (!confirmed || !mounted) return;
    final ok = await runAction(
      context,
      () => _api.deleteCategory(category.id),
      success: 'Категорію видалено',
    );
    if (!ok) return;
    if (_category?.id == category.id) {
      _category = null;
      _product = null;
      _products = null;
      _variants = null;
    }
    _reloadCategories();
  }

  // ── Products ──
  Future<void> _createProduct() async {
    final category = _category;
    if (category == null) return;
    final name = await askName(
      context,
      title: 'Новий товар · ${category.name}',
    );
    if (name == null || !mounted) return;
    final ok = await runAction(
      context,
      () => _api.createProduct(category.id, name),
      success: 'Товар створено. Додайте йому варіацію з ціною.',
    );
    if (ok) _reloadProducts();
  }

  Future<void> _renameProduct(Product product) async {
    final name = await askName(
      context,
      title: 'Перейменувати товар',
      initial: product.name,
    );
    if (name == null || !mounted) return;
    final ok = await runAction(
      context,
      () => _api.renameProduct(product.id, name),
    );
    if (!ok) return;
    if (_product?.id == product.id) {
      _product = Product(id: product.id, name: name);
    }
    _reloadProducts();
  }

  Future<void> _deleteProduct(Product product) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Видалити товар?',
      message: 'Товар «${product.name}» зникне з каси разом із варіаціями.',
    );
    if (!confirmed || !mounted) return;
    final ok = await runAction(
      context,
      () => _api.deleteProduct(product.id),
      success: 'Товар видалено',
    );
    if (!ok) return;
    if (_product?.id == product.id) {
      _product = null;
      _variants = null;
    }
    _reloadProducts();
  }

  // ── Variants ──
  Future<void> _createVariant() async {
    final product = _product;
    if (product == null) return;
    final saved = await showCatalogDialog(
      context,
      NewVariantDialog(outletId: _outletId, product: product),
    );
    if (saved) _reloadVariants();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _single = constraints.maxWidth < kSplitWidth;
        return Padding(
          padding: sectionPadding(constraints.maxWidth),
          child: _single
              ? (_product != null
                    ? _variantsPane()
                    : _category != null || _searching || _searchOpen
                    ? _productsPane()
                    : _categoriesPane())
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: _categoriesPane()),
                    const SizedBox(width: 16),
                    Expanded(flex: 4, child: _productsPane()),
                    const SizedBox(width: 16),
                    Expanded(flex: 5, child: _variantsPane()),
                  ],
                ),
        );
      },
    );
  }

  Widget _categoriesPane() {
    return PanelCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Категорії',
            actions: [
              if (_single) ...[
                IconButton(
                  tooltip: 'Пошук товару',
                  onPressed: () => setState(() => _searchOpen = true),
                  icon: const Icon(Icons.search),
                ),
                const SizedBox(width: 4),
              ],
              IconButton.filledTonal(
                tooltip: 'Нова категорія',
                onPressed: _createCategory,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: AsyncView<List<Category>>(
              future: _categories,
              onRetry: _reloadCategories,
              builder: (context, categories) => categories.isEmpty
                  ? const EmptyState(
                      icon: Icons.folder_open_outlined,
                      text: 'Категорій ще немає',
                    )
                  : ListView(
                      children: [
                        for (final c in categories)
                          PaneTile(
                            title: c.name,
                            leading: const Icon(
                              Icons.folder_outlined,
                              color: PanelColors.accent,
                            ),
                            selected: !_searching && c.id == _category?.id,
                            onTap: () => _pickCategory(c),
                            trailing: RowMenu(
                              editLabel: 'Перейменувати',
                              onEdit: () => _renameCategory(c),
                              onDelete: () => _deleteCategory(c),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _productsPane() {
    final products = _products;
    return PanelCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: _searching || _searchOpen
                ? 'Пошук'
                : (_category?.name ?? 'Товари'),
            subtitle: _searching || _searchOpen ? 'по всій точці' : null,
            onBack: _single ? _backToCategories : null,
            actions: [
              IconButton.filledTonal(
                tooltip: 'Новий товар',
                onPressed: _category == null || _searching
                    ? null
                    : _createProduct,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            autofocus: _searchOpen,
            onChanged: _onSearch,
            decoration: InputDecoration(
              hintText: 'Знайти товар за назвою',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searching
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        _reloadProducts();
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: products == null
                ? EmptyState(
                    icon: _single ? Icons.search : Icons.arrow_back,
                    text: _single
                        ? 'Введіть назву товару'
                        : 'Оберіть категорію ліворуч',
                  )
                : AsyncView<List<Product>>(
                    future: products,
                    onRetry: _reloadProducts,
                    builder: (context, list) => list.isEmpty
                        ? EmptyState(
                            icon: Icons.local_cafe_outlined,
                            text: _searching
                                ? 'Нічого не знайдено'
                                : 'У категорії ще немає товарів',
                          )
                        : ListView(
                            children: [
                              for (final p in list)
                                PaneTile(
                                  title: p.name,
                                  subtitle: p.variants.isEmpty
                                      ? null
                                      : p.variants
                                            .map((v) => formatMoney(v.price))
                                            .join(' · '),
                                  selected: p.id == _product?.id,
                                  onTap: () => _pickProduct(p),
                                  trailing: RowMenu(
                                    editLabel: 'Перейменувати',
                                    onEdit: () => _renameProduct(p),
                                    onDelete: () => _deleteProduct(p),
                                  ),
                                ),
                            ],
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _variantsPane() {
    final product = _product;
    final variants = _variants;
    return PanelCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: product?.name ?? 'Варіації',
            onBack: _single ? _backToProducts : null,
            subtitle: product == null
                ? null
                : 'Те, що продається на касі: розмір, ціна, рецепт, опції',
            actions: [
              FilledButton.icon(
                onPressed: product == null ? null : _createVariant,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Варіація'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: variants == null
                ? const EmptyState(
                    icon: Icons.arrow_back,
                    text: 'Оберіть товар, щоб побачити його варіації',
                  )
                : AsyncView<List<Variant>>(
                    future: variants,
                    onRetry: _reloadVariants,
                    builder: (context, list) => list.isEmpty
                        ? EmptyState(
                            icon: Icons.sell_outlined,
                            text:
                                'Без варіації товар не з’явиться на касі. '
                                'Додайте першу.',
                            action: FilledButton.icon(
                              onPressed: _createVariant,
                              icon: const Icon(Icons.add),
                              label: const Text('Додати варіацію'),
                            ),
                          )
                        : ListView.separated(
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) => _VariantCard(
                              variant: list[index],
                              onRecipe: () => showCatalogDialog(
                                context,
                                RecipeDialog(
                                  outletId: _outletId,
                                  variant: list[index],
                                ),
                              ),
                              onOptions: () => showCatalogDialog(
                                context,
                                VariantOptionsDialog(
                                  outletId: _outletId,
                                  variant: list[index],
                                ),
                              ),
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _VariantCard extends StatelessWidget {
  const _VariantCard({
    required this.variant,
    required this.onRecipe,
    required this.onOptions,
  });

  final Variant variant;
  final VoidCallback onRecipe;
  final VoidCallback onOptions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF7F4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PanelColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  variant.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatMoney(variant.price),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: PanelColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (variant.unitName != null)
                Pill('за ${variant.unitName}', color: PanelColors.muted),
              OutlinedButton.icon(
                onPressed: onRecipe,
                icon: const Icon(Icons.receipt_outlined, size: 18),
                label: const Text('Рецепт'),
              ),
              OutlinedButton.icon(
                onPressed: onOptions,
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Опції'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
