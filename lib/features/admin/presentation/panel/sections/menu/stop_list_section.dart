import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/models/menu.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_widgets.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// One tap per variant, for the barista on shift: every variant of every
/// product shown in the menu, grouped by category. Big rows, no table, so it
/// works on a phone too. A tap takes effect at once.
class StopListSection extends StatefulWidget {
  const StopListSection({required this.outlet, super.key});

  final Outlet outlet;

  @override
  State<StopListSection> createState() => _StopListSectionState();
}

class _StopListSectionState extends State<StopListSection> with MenuTreeLoader {
  final _search = TextEditingController();
  bool _onlyStopped = false;

  /// Variants whose tap is still on its way to the backend.
  final Set<int> _pending = {};

  @override
  int get outletId => widget.outlet.id;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setLocal(int variantId, {required bool available}) {
    final current = tree;
    if (current == null) return;
    setState(() {
      tree = MenuTree(
        venue: current.venue,
        categories: [
          for (final c in current.categories)
            c.copyWith(
              products: [
                for (final p in c.products)
                  p.copyWith(
                    variants: [
                      for (final v in p.variants)
                        if (v.variantId == variantId)
                          v.copyWith(isAvailable: available)
                        else
                          v,
                    ],
                  ),
              ],
            ),
        ],
      );
    });
  }

  Future<void> _toggle(MenuProduct product, MenuVariant variant) async {
    final available = !variant.isAvailable;
    final title = product.variants.length > 1
        ? '${product.title}, ${variant.label}'
        : product.title;
    final messenger = ScaffoldMessenger.of(context);
    _pending.add(variant.variantId);
    _setLocal(variant.variantId, available: available);
    try {
      await menuRepo.setAvailability(variant.variantId, available: available);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              available ? 'Повернуто в меню: $title' : 'У стоп-листі: $title',
            ),
          ),
        );
    } on Object catch (e) {
      _setLocal(variant.variantId, available: !available);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: PanelColors.danger,
          content: Text('Помилка: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _pending.remove(variant.variantId));
    }
  }

  bool _matches(MenuProduct product, MenuVariant variant) {
    if (_onlyStopped && variant.isAvailable) return false;
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return true;
    return [
      product.posName,
      product.title,
      variant.posName,
      variant.label,
    ].any((text) => text.toLowerCase().contains(query));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: sectionPaddingOf(context),
      child: treeView((tree) {
        final stopped = [
          for (final c in tree.categories)
            for (final p in c.products)
              if (p.isVisible)
                for (final v in p.variants)
                  if (!v.isAvailable) v,
        ].length;
        final groups = [
          for (final c in tree.categories)
            (
              c,
              [
                for (final p in c.products)
                  if (p.isVisible && p.variants.any((v) => _matches(p, v))) p,
              ],
            ),
        ].where((g) => g.$2.isNotEmpty).toList();
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Знайти позицію',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilterChip(
                      label: Text('У стоп-листі · $stopped'),
                      selected: _onlyStopped,
                      onSelected: (v) => setState(() => _onlyStopped = v),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: groups.isEmpty
                      ? PanelCard(
                          child: EmptyState(
                            icon: _onlyStopped
                                ? Icons.check_circle_outline
                                : Icons.search_off,
                            text: _onlyStopped
                                ? 'Усе в наявності'
                                : 'Нічого не знайдено',
                          ),
                        )
                      : ListView(
                          children: [
                            for (final (category, products) in groups) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                                child: Text(
                                  category.title.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: PanelColors.muted,
                                  ),
                                ),
                              ),
                              for (final p in products)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: _ProductCard(
                                    product: p,
                                    variants: [
                                      for (final v in p.variants)
                                        if (_matches(p, v)) v,
                                    ],
                                    pending: _pending,
                                    onToggle: (v) => _toggle(p, v),
                                  ),
                                ),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.variants,
    required this.pending,
    required this.onToggle,
  });

  final MenuProduct product;
  final List<MenuVariant> variants;
  final Set<int> pending;
  final ValueChanged<MenuVariant> onToggle;

  @override
  Widget build(BuildContext context) {
    final single = product.variants.length == 1;
    return PanelCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          if (!single)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  MenuImage(product.imageUrl, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      product.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          for (final v in variants)
            InkWell(
              // The switch is the keyboard stop; the row is a larger mouse
              // and touch target for the same toggle, not a second stop.
              canRequestFocus: false,
              onTap: pending.contains(v.variantId) ? null : () => onToggle(v),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    if (single) ...[
                      MenuImage(product.imageUrl, size: 32),
                      const SizedBox(width: 12),
                    ] else
                      const SizedBox(width: 44),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            single ? product.title : v.label,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: single
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              decoration: v.isAvailable
                                  ? null
                                  : TextDecoration.lineThrough,
                              color: v.isAvailable
                                  ? PanelColors.text
                                  : PanelColors.muted,
                            ),
                          ),
                          Text(
                            v.isAvailable
                                ? formatMoney(v.price)
                                : 'Немає в наявності',
                            style: TextStyle(
                              fontSize: 12,
                              color: v.isAvailable
                                  ? PanelColors.muted
                                  : PanelColors.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                    LabeledSwitch(
                      label: single
                          ? 'В наявності: ${product.title}'
                          : 'В наявності: ${product.title}, ${v.label}',
                      value: v.isAvailable,
                      onChanged: pending.contains(v.variantId)
                          ? null
                          : (_) => onToggle(v),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
