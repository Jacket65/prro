import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/models/menu.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_product_dialog.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_widgets.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// The menu's products: the till's categories on the left, the picked
/// category's products on the right in menu order (drag to reorder). A search
/// looks across every category. Products are created in "Каталог"; here they
/// get their menu face.
class MenuItemsSection extends StatefulWidget {
  const MenuItemsSection({required this.outlet, super.key});

  final Outlet outlet;

  @override
  State<MenuItemsSection> createState() => _MenuItemsSectionState();
}

class _MenuItemsSectionState extends State<MenuItemsSection>
    with MenuTreeLoader {
  final _search = TextEditingController();
  int? _categoryId;
  bool _single = false;

  @override
  int get outletId => widget.outlet.id;

  String get _query => _search.text.trim().toLowerCase();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  MenuCategory? _category(MenuTree tree) =>
      tree.categories.where((c) => c.categoryId == _categoryId).firstOrNull ??
      (_single ? null : tree.categories.firstOrNull);

  bool _matches(MenuProduct p) {
    final query = _query;
    if (query.isEmpty) return true;
    return [
      p.posName,
      for (final locale in MenuLocale.values) p.name.of(locale),
    ].any((name) => name.toLowerCase().contains(query));
  }

  void _replaceCategory(MenuCategory category) {
    final current = tree;
    if (current == null) return;
    setState(() {
      tree = MenuTree(
        venue: current.venue,
        categories: [
          for (final c in current.categories)
            if (c.categoryId == category.categoryId) category else c,
        ],
      );
    });
  }

  Future<void> _edit(MenuProduct product) async {
    final enabled = tree?.venue.enabledLocales ?? const {MenuLocale.uk};
    await showMenuDialog<bool>(
      context,
      MenuProductDialog(product: product, enabledLocales: enabled),
    );
    if (mounted) await reload();
  }

  Future<void> _setVisible(
    MenuCategory category,
    MenuProduct product, {
    required bool visible,
  }) async {
    final updated = product.copyWith(isVisible: visible);
    _replaceCategory(
      category.copyWith(
        products: [
          for (final p in category.products)
            if (p.productId == product.productId) updated else p,
        ],
      ),
    );
    final ok = await runAction(
      context,
      () => menuRepo.updateProduct(updated),
      success: visible ? 'Позицію показано в меню' : 'Позицію приховано',
    );
    if (!ok && mounted) await reload();
  }

  Future<void> _reorder(MenuCategory category, int from, int to) async {
    final products = [...category.products];
    final item = products.removeAt(from);
    products.insert(to, item);
    _replaceCategory(category.copyWith(products: products));
    final ok = await runAction(
      context,
      () => menuRepo.reorderProducts(category.categoryId, [
        for (final p in products) p.productId,
      ]),
    );
    if (!ok && mounted) await reload();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _single = constraints.maxWidth < kSplitWidth;
        return Padding(
          padding: sectionPadding(constraints.maxWidth),
          child: treeView((tree) {
            if (tree.categories.isEmpty) {
              return const PanelCard(
                child: EmptyState(
                  icon: Icons.restaurant_menu,
                  text:
                      'У касі ще немає категорій. Створіть їх і товари в '
                      'розділі «Каталог», і вони з’являться тут.',
                ),
              );
            }
            final category = _category(tree);
            final searching = _query.isNotEmpty;
            if (_single) {
              return category != null || searching
                  ? _productsPane(tree, category)
                  : _categoriesPane(tree, category);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _categoriesPane(tree, category)),
                const SizedBox(width: 16),
                Expanded(flex: 7, child: _productsPane(tree, category)),
              ],
            );
          }),
        );
      },
    );
  }

  Widget _categoriesPane(MenuTree tree, MenuCategory? selected) {
    return PanelCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Категорії',
            count: tree.categories.length,
            actions: [OpenMenuButton(tree.venue.publicUrl)],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              children: [
                for (final c in tree.categories)
                  PaneTile(
                    title: c.title,
                    subtitle:
                        '${c.products.length} поз.'
                        '${c.isVisible ? '' : ' · прихована'}',
                    leading: Icon(
                      c.isVisible
                          ? Icons.folder_outlined
                          : Icons.visibility_off_outlined,
                      color: c.isVisible
                          ? PanelColors.accent
                          : PanelColors.muted,
                    ),
                    selected:
                        _query.isEmpty && c.categoryId == selected?.categoryId,
                    onTap: () => setState(() {
                      _search.clear();
                      _categoryId = c.categoryId;
                    }),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _productsPane(MenuTree tree, MenuCategory? category) {
    final searching = _query.isNotEmpty;
    final rows = searching
        ? [
            for (final c in tree.categories)
              for (final p in c.products)
                if (_matches(p)) (c, p),
          ]
        : [
            for (final p in category?.products ?? const <MenuProduct>[])
              (category!, p),
          ];
    return PanelCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: searching ? 'Пошук' : (category?.title ?? 'Позиції'),
            count: rows.length,
            onBack: _single
                ? () => setState(() {
                    _search.clear();
                    _categoryId = null;
                  })
                : null,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Знайти позицію в усіх категоріях',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searching
                  ? IconButton(
                      tooltip: 'Очистити пошук',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_search.clear),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: rows.isEmpty
                ? EmptyState(
                    icon: Icons.local_cafe_outlined,
                    text: searching
                        ? 'Нічого не знайдено'
                        : 'У категорії ще немає товарів. Додайте їх у '
                              '«Каталозі».',
                  )
                : searching
                ? ListView(
                    children: [
                      for (final (c, p) in rows)
                        _ProductRow(
                          key: ValueKey(p.productId),
                          product: p,
                          categoryName: c.title,
                          onTap: () => _edit(p),
                          onVisible: (v) => _setVisible(c, p, visible: v),
                        ),
                    ],
                  )
                : ReorderableListView(
                    buildDefaultDragHandles: false,
                    onReorderItem: (from, to) => _reorder(category!, from, to),
                    children: [
                      for (final (index, (c, p)) in rows.indexed)
                        _ProductRow(
                          key: ValueKey(p.productId),
                          product: p,
                          dragIndex: index,
                          count: rows.length,
                          onMove: (from, to) => _reorder(category!, from, to),
                          onTap: () => _edit(p),
                          onVisible: (v) => _setVisible(c, p, visible: v),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    required this.product,
    required this.onTap,
    required this.onVisible,
    this.dragIndex,
    this.count = 0,
    this.onMove,
    this.categoryName,
    super.key,
  });

  final MenuProduct product;
  final VoidCallback onTap;
  final ValueChanged<bool> onVisible;

  /// Shows a drag handle when set (the list is reorderable).
  final int? dragIndex;
  final int count;
  final void Function(int from, int to)? onMove;

  /// Shown in search results, where rows come from several categories.
  final String? categoryName;

  /// Below this row width the pills move under the name and the pencil goes
  /// (the whole row opens the editor anyway), so the name keeps its room.
  static const double _narrowWidth = 520;

  @override
  Widget build(BuildContext context) {
    final availability = menuAvailability(product);
    final labels = product.variants.length > 1
        ? product.variants.map((v) => v.label).join(' / ')
        : null;
    final dragIndex = this.dragIndex;
    final onMove = this.onMove;
    final visible = product.isVisible;
    final pills = [
      for (final badge in MenuBadge.values)
        if (product.badges.contains(badge))
          Pill(badge.label, color: PanelColors.accent),
      Pill(availability.label, color: availability.color),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < _narrowWidth;
        final details = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    product.title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: visible ? PanelColors.text : PanelColors.muted,
                    ),
                  ),
                ),
                if (product.isHot) ...[
                  const SizedBox(width: 4),
                  const Tooltip(
                    message: 'Гарячий / теплий',
                    child: Icon(
                      Icons.local_fire_department,
                      size: 16,
                      color: PanelColors.warning,
                      semanticLabel: 'Гарячий',
                    ),
                  ),
                ],
              ],
            ),
            // A hidden product says so in words, not through transparency,
            // which would drop the text below AA contrast.
            Text(
              [
                if (!visible) 'приховано',
                ?categoryName,
                menuPrices(product),
                ?labels,
              ].join(' · '),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: PanelColors.muted,
                fontFeatures: kTabular,
              ),
            ),
            if (narrow) ...[
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: pills),
            ],
          ],
        );
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  if (dragIndex != null && onMove != null)
                    ReorderHandle(
                      index: dragIndex,
                      count: count,
                      label: product.title,
                      onMove: onMove,
                    ),
                  Opacity(
                    opacity: visible ? 1 : 0.45,
                    child: MenuImage(product.imageUrl),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: details),
                  if (!narrow)
                    for (final pill in pills)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: pill,
                      ),
                  const SizedBox(width: 4),
                  Tooltip(
                    message: visible
                        ? 'Показується в меню'
                        : 'Приховано з меню',
                    child: LabeledSwitch(
                      label: 'Показувати в меню: ${product.title}',
                      value: visible,
                      onChanged: onVisible,
                    ),
                  ),
                  if (!narrow)
                    IconButton(
                      tooltip: 'Редагувати',
                      onPressed: onTap,
                      icon: const Icon(Icons.edit_outlined, size: 19),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
