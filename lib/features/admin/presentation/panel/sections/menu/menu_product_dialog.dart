import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/models/menu.dart';
import 'package:prro/features/admin/domain/repositories/menu_repository_i.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_widgets.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// One product's menu data and its variants in one form. A single language
/// switch at the top drives every translated field of the dialog.
///
/// The till owns the names and prices shown read-only here; they change in
/// the "Каталог" section. The photo is uploaded at once, apart from Save.
class MenuProductDialog extends StatefulWidget {
  const MenuProductDialog({
    required this.product,
    required this.enabledLocales,
    super.key,
  });

  final MenuProduct product;
  final Set<MenuLocale> enabledLocales;

  @override
  State<MenuProductDialog> createState() => _MenuProductDialogState();
}

class _MenuProductDialogState extends State<MenuProductDialog> {
  final _formKey = GlobalKey<FormState>();
  late final MenuRepositoryI _repo = context.read<MenuRepositoryI>();

  MenuLocale _locale = MenuLocale.uk;
  late final _name = LocalizedControllers(widget.product.name);
  late final _description = LocalizedControllers(widget.product.description);
  late bool _hot = widget.product.isHot;
  late bool _visible = widget.product.isVisible;
  late final Set<MenuBadge> _badges = {...widget.product.badges};
  late String? _imageUrl = widget.product.imageUrl;

  late final List<MenuVariant> _variants = [...widget.product.variants];
  late final Map<int, LocalizedControllers> _labels = {
    for (final v in _variants) v.variantId: LocalizedControllers(v.name),
  };
  late final Map<int, LocalizedControllers> _volumes = {
    for (final v in _variants) v.variantId: LocalizedControllers(v.volume),
  };
  late final Map<int, bool> _available = {
    for (final v in _variants) v.variantId: v.isAvailable,
  };

  bool _busy = false;
  bool _imageBusy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    for (final c in [..._labels.values, ..._volumes.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _imageBusy = true);
    final productId = widget.product.productId;
    await runAction(context, () async {
      final file = await pickMenuImage();
      if (file == null) return;
      final url = await _repo.uploadProductImage(productId, file);
      if (mounted) setState(() => _imageUrl = url);
    });
    if (mounted) setState(() => _imageBusy = false);
  }

  Future<void> _removeImage() async {
    setState(() => _imageBusy = true);
    final ok = await runAction(
      context,
      () => _repo.deleteProductImage(widget.product.productId),
    );
    if (!mounted) return;
    setState(() {
      _imageBusy = false;
      if (ok) _imageUrl = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final original = widget.product;
    final ok = await runAction(context, () async {
      await _repo.updateProduct(
        original.copyWith(
          name: _name.value,
          description: _description.value,
          isHot: _hot,
          badges: _badges,
          isVisible: _visible,
        ),
      );
      for (final v in _variants) {
        await _repo.updateVariant(
          v.copyWith(
            name: _labels[v.variantId]!.value,
            volume: _volumes[v.variantId]!.value,
            isAvailable: _available[v.variantId],
          ),
        );
      }
      final order = [for (final v in _variants) v.variantId];
      final before = [for (final v in original.variants) v.variantId];
      if (order.join(',') != before.join(',')) {
        await _repo.reorderVariants(original.productId, order);
      }
    }, success: 'Позицію збережено');
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _busy = false);
    }
  }

  void _moveVariant(int from, int to) => setState(() {
    final item = _variants.removeAt(from);
    _variants.insert(to, item);
  });

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final screen = MediaQuery.sizeOf(context).width;
    final width = (screen - 48).clamp(320.0, 820.0);
    final wide = width >= 700;
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: ValueKey('name-$_locale'),
          controller: _name[_locale],
          maxLength: 120,
          decoration: InputDecoration(
            labelText: 'Назва (${_locale.short})',
            hintText: _locale.isDefault ? product.posName : null,
            helperText: _locale.isDefault
                ? 'Якщо порожньо, як у касі: «${product.posName}»'
                : 'Якщо порожньо, українською',
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          key: ValueKey('description-$_locale'),
          controller: _description[_locale],
          maxLength: 600,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Опис',
            helperText: 'Склад, смак, особливості. Потрапляє в schema.org.',
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Варіанти · ${_variants.length}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'Назву й ціну веде каса (розділ «Каталог»). Тут задаються підпис '
          'у меню, об’єм і наявність. Порядок змінюється перетягуванням за '
          'ручку або Alt+↑ / Alt+↓.',
          style: TextStyle(fontSize: 12, color: PanelColors.muted),
        ),
        const SizedBox(height: 8),
        if (_variants.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Без варіантів позиція не з’явиться в меню. Додайте варіацію в '
              '«Каталозі».',
              style: TextStyle(color: PanelColors.warning),
            ),
          )
        else
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: _moveVariant,
            children: [
              for (final (index, v) in _variants.indexed)
                _VariantRow(
                  key: ValueKey(v.variantId),
                  index: index,
                  count: _variants.length,
                  onMove: _moveVariant,
                  variant: v,
                  locale: _locale,
                  label: _labels[v.variantId]!,
                  volume: _volumes[v.variantId]!,
                  available: _available[v.variantId]!,
                  onAvailable: (value) =>
                      setState(() => _available[v.variantId] = value),
                ),
            ],
          ),
      ],
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Фото', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, c) =>
                MenuImage(_imageUrl, size: c.maxHeight, width: c.maxWidth),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: _imageBusy || _busy ? null : _pickImage,
              icon: _imageBusy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_outlined, size: 18),
              label: Text(_imageUrl == null ? 'Завантажити' : 'Замінити'),
            ),
            if (_imageUrl != null)
              TextButton(
                onPressed: _imageBusy || _busy ? null : _removeImage,
                child: const Text('Прибрати'),
              ),
          ],
        ),
        const Text(
          'JPG, PNG або WebP до 10 МБ. Фото зберігається одразу.',
          style: TextStyle(fontSize: 12, color: PanelColors.muted),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _visible,
          onChanged: (v) => setState(() => _visible = v),
          title: const Text('Показувати в меню'),
          subtitle: const Text('Вимкнена позиція повністю зникає'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _hot,
          onChanged: (v) => setState(() => _hot = v),
          secondary: Icon(
            Icons.local_fire_department_outlined,
            color: _hot ? PanelColors.warning : PanelColors.muted,
          ),
          title: const Text('Гарячий / теплий'),
          subtitle: const Text('Вогник біля назви'),
        ),
        const SizedBox(height: 8),
        const Text('Бейджі', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final badge in MenuBadge.values)
              FilterChip(
                label: Text(badge.label),
                selected: _badges.contains(badge),
                onSelected: (on) => setState(
                  () => on ? _badges.add(badge) : _badges.remove(badge),
                ),
              ),
          ],
        ),
      ],
    );
    return AlertDialog(
      title: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.title, overflow: TextOverflow.ellipsis),
                Text(
                  'У касі: ${product.posName} · ${menuPrices(product)}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: PanelColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          LocaleSwitch(
            selected: _locale,
            enabled: widget.enabledLocales,
            onChanged: (l) => setState(() => _locale = l),
          ),
        ],
      ),
      content: SizedBox(
        width: width,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: main),
                      const SizedBox(width: 24),
                      Expanded(flex: 2, child: side),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [main, const SizedBox(height: 16), side],
                  ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Скасувати'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Зберегти'),
        ),
      ],
    );
  }
}

class _VariantRow extends StatelessWidget {
  const _VariantRow({
    required this.index,
    required this.count,
    required this.onMove,
    required this.variant,
    required this.locale,
    required this.label,
    required this.volume,
    required this.available,
    required this.onAvailable,
    super.key,
  });

  final int index;
  final int count;
  final void Function(int from, int to) onMove;
  final MenuVariant variant;
  final MenuLocale locale;
  final LocalizedControllers label;
  final LocalizedControllers volume;
  final bool available;
  final ValueChanged<bool> onAvailable;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PanelCard(
        padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReorderHandle(
              index: index,
              count: count,
              label: variant.posName,
              onMove: onMove,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          variant.posName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        formatMoney(variant.price),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFeatures: kTabular,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          key: ValueKey('label-${variant.variantId}-$locale'),
                          controller: label[locale],
                          maxLength: 60,
                          decoration: InputDecoration(
                            labelText: 'Підпис (${locale.short})',
                            hintText: locale.isDefault ? 'Купаж' : 'Blend',
                            counterText: '',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          key: ValueKey('volume-${variant.variantId}-$locale'),
                          controller: volume[locale],
                          maxLength: 40,
                          decoration: InputDecoration(
                            labelText: 'Об’єм / вага',
                            hintText: locale.isDefault ? '250 мл' : '250 ml',
                            counterText: '',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                LabeledSwitch(
                  label: 'В наявності: ${variant.posName}',
                  value: available,
                  onChanged: onAvailable,
                ),
                Text(
                  available ? 'є' : 'немає',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: available ? PanelColors.success : PanelColors.danger,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
