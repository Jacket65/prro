import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/models/menu.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/domain/repositories/menu_repository_i.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_widgets.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// The till's categories as the menu shows them: order (drag), visibility,
/// translated names and the slug used as the `#anchor` on the page.
/// Categories are created and deleted in "Каталог".
class MenuCategoriesSection extends StatefulWidget {
  const MenuCategoriesSection({required this.outlet, super.key});

  final Outlet outlet;

  @override
  State<MenuCategoriesSection> createState() => _MenuCategoriesSectionState();
}

class _MenuCategoriesSectionState extends State<MenuCategoriesSection>
    with MenuTreeLoader {
  @override
  int get outletId => widget.outlet.id;

  void _setCategories(List<MenuCategory> categories) {
    final current = tree;
    if (current == null) return;
    setState(
      () => tree = MenuTree(venue: current.venue, categories: categories),
    );
  }

  Future<void> _reorder(List<MenuCategory> list, int from, int to) async {
    final categories = [...list];
    final item = categories.removeAt(from);
    categories.insert(to, item);
    _setCategories(categories);
    final ok = await runAction(
      context,
      () => menuRepo.reorderCategories(outletId, [
        for (final c in categories) c.categoryId,
      ]),
    );
    if (!ok && mounted) await reload();
  }

  Future<void> _setVisible(
    List<MenuCategory> list,
    MenuCategory category, {
    required bool visible,
  }) async {
    final updated = category.copyWith(isVisible: visible);
    _setCategories([
      for (final c in list)
        if (c.categoryId == category.categoryId) updated else c,
    ]);
    final ok = await runAction(
      context,
      () => menuRepo.updateCategory(updated),
      success: visible ? 'Категорію показано' : 'Категорію приховано',
    );
    if (!ok && mounted) await reload();
  }

  Future<void> _edit(MenuCategory category, Set<MenuLocale> enabled) async {
    final saved = await showMenuDialog<bool>(
      context,
      _CategoryDialog(category: category, enabledLocales: enabled),
    );
    if ((saved ?? false) && mounted) await reload();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: sectionPaddingOf(context),
      child: treeView((tree) {
        final categories = tree.categories;
        final enabled = tree.venue.enabledLocales;
        return PanelCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: 'Категорії меню',
                count: categories.length,
                actions: [OpenMenuButton(tree.venue.publicUrl)],
              ),
              const SizedBox(height: 4),
              const Text(
                'Перетягніть за ручку (або Alt+↑ / Alt+↓), щоб змінити '
                'порядок у меню. Нові категорії '
                'створюються в «Каталозі».',
                style: TextStyle(fontSize: 12, color: PanelColors.muted),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: categories.isEmpty
                    ? const EmptyState(
                        icon: Icons.folder_open_outlined,
                        text: 'У касі ще немає категорій',
                      )
                    : ReorderableListView(
                        buildDefaultDragHandles: false,
                        onReorderItem: (from, to) =>
                            _reorder(categories, from, to),
                        children: [
                          for (final (index, c) in categories.indexed)
                            _CategoryRow(
                              key: ValueKey(c.categoryId),
                              index: index,
                              count: categories.length,
                              onMove: (from, to) =>
                                  _reorder(categories, from, to),
                              category: c,
                              onTap: () => _edit(c, enabled),
                              onVisible: (v) =>
                                  _setVisible(categories, c, visible: v),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.index,
    required this.count,
    required this.onMove,
    required this.category,
    required this.onTap,
    required this.onVisible,
    super.key,
  });

  final int index;
  final int count;
  final void Function(int from, int to) onMove;
  final MenuCategory category;
  final VoidCallback onTap;
  final ValueChanged<bool> onVisible;

  @override
  Widget build(BuildContext context) {
    final renamed = category.title != category.posName;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              ReorderHandle(
                index: index,
                count: count,
                label: category.title,
                onMove: onMove,
              ),
              const SizedBox(width: 4),
              // A hidden category says so in words and in a muted title, not
              // through transparency, which would drop the text below AA.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: category.isVisible
                            ? PanelColors.text
                            : PanelColors.muted,
                      ),
                    ),
                    Text(
                      [
                        if (!category.isVisible) 'прихована',
                        if (category.slug.isEmpty)
                          'без якоря'
                        else
                          '#${category.slug}',
                        '${category.products.length} поз.',
                        if (renamed) 'у касі: ${category.posName}',
                      ].join(' · '),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: PanelColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: category.isVisible
                    ? 'Показується в меню'
                    : 'Приховано з меню',
                child: LabeledSwitch(
                  label: 'Показувати в меню: ${category.title}',
                  value: category.isVisible,
                  onChanged: onVisible,
                ),
              ),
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
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({required this.category, required this.enabledLocales});

  final MenuCategory category;
  final Set<MenuLocale> enabledLocales;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  MenuLocale _locale = MenuLocale.uk;
  late final _name = LocalizedControllers(widget.category.name);
  late final _description = LocalizedControllers(widget.category.description);
  late final _slug = TextEditingController(
    text: widget.category.slug.isEmpty
        ? slugify(widget.category.title)
        : widget.category.slug,
  );
  late bool _visible = widget.category.isVisible;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _slug.dispose();
    super.dispose();
  }

  void _slugFromName() {
    final name = _name[MenuLocale.uk].text.trim();
    setState(
      () => _slug.text = slugify(name.isEmpty ? widget.category.posName : name),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final repo = context.read<MenuRepositoryI>();
    final ok = await runAction(
      context,
      () => repo.updateCategory(
        widget.category.copyWith(
          name: _name.value,
          description: _description.value,
          slug: _slug.text.trim(),
          isVisible: _visible,
        ),
      ),
      success: 'Категорію збережено',
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    return FormDialog(
      title: category.title,
      formKey: _formKey,
      width: 520,
      busy: _busy,
      onSubmit: _save,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: LocaleSwitch(
            selected: _locale,
            enabled: widget.enabledLocales,
            onChanged: (l) => setState(() => _locale = l),
          ),
        ),
        TextFormField(
          key: ValueKey('name-$_locale'),
          controller: _name[_locale],
          maxLength: 120,
          decoration: InputDecoration(
            labelText: 'Назва (${_locale.short})',
            hintText: _locale.isDefault ? category.posName : null,
            helperText: _locale.isDefault
                ? 'Якщо порожньо, як у касі: «${category.posName}»'
                : 'Якщо порожньо, українською',
          ),
        ),
        TextFormField(
          key: ValueKey('description-$_locale'),
          controller: _description[_locale],
          maxLength: 500,
          minLines: 2,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Опис'),
        ),
        TextFormField(
          controller: _slug,
          validator: validateSlug,
          decoration: InputDecoration(
            labelText: 'Slug (якір на сторінці)',
            helperText: 'Латиниця, цифри й дефіс: меню/#slug',
            suffixIcon: IconButton(
              tooltip: 'Згенерувати з назви',
              onPressed: _slugFromName,
              icon: const Icon(Icons.auto_fix_high_outlined),
            ),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _visible,
          onChanged: (v) => setState(() => _visible = v),
          title: const Text('Показувати в меню'),
        ),
      ],
    );
  }
}
