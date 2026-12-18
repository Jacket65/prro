import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/widgets/lines_editor.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// Shows a catalog dialog with the panel's API in reach (a dialog route sits
/// outside the section's provider subtree). Returns whether it saved.
Future<bool> showCatalogDialog(BuildContext context, Widget dialog) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => RepositoryProvider.value(
      value: context.read<AdminPanelApi>(),
      child: dialog,
    ),
  );
  return saved ?? false;
}

/// The outlet's ingredients and the unit names, which every recipe editor
/// needs to fill its dropdowns and unit suffixes.
class StockRefs {
  const StockRefs(this.ingredients, this.units);

  static Future<StockRefs> load(AdminPanelApi api, int outletId) async {
    final (ingredients, units) = await (
      api.ingredients(outletId),
      api.units(),
    ).wait;
    return StockRefs(ingredients, {for (final u in units) u.id: u.name});
  }

  final List<Ingredient> ingredients;
  final Map<int, String> units;
}

/// A new variant: name, price and its recipe (the backend wants at least one
/// line, because a sale deducts stock by it).
class NewVariantDialog extends StatefulWidget {
  const NewVariantDialog({
    required this.outletId,
    required this.product,
    super.key,
  });

  final int outletId;
  final Product product;

  @override
  State<NewVariantDialog> createState() => _NewVariantDialogState();
}

class _NewVariantDialogState extends State<NewVariantDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product.name);
  final _price = TextEditingController();
  final _lines = [EditableLine()];
  late final Future<StockRefs> _refs = StockRefs.load(
    context.read<AdminPanelApi>(),
    widget.outletId,
  );
  String? _linesError;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final (recipe, error) = collectLines(_lines);
    setState(() => _linesError = error);
    if (!_formKey.currentState!.validate() || error != null) return;
    final api = context.read<AdminPanelApi>();
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => api.createVariant(
        widget.product.id,
        name: _name.text.trim(),
        price: parseInput(_price.text)!,
        recipe: recipe,
      ),
      success: 'Варіацію створено',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: 'Нова варіація · ${widget.product.name}',
      formKey: _formKey,
      width: 560,
      busy: _busy,
      onSubmit: _submit,
      children: [
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: _name,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Назва',
                  hintText: 'Напр. «Лате 400 мл»',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Вкажіть назву' : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Ціна',
                  suffixText: '₴',
                ),
                validator: (v) {
                  final price = parseInput(v ?? '');
                  return price == null || price.sign < 0
                      ? 'Некоректна ціна'
                      : null;
                },
              ),
            ),
          ],
        ),
        const Text(
          'Рецепт на одну порцію',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        _RefsBuilder(
          future: _refs,
          builder: (refs) => LinesEditor(
            lines: _lines,
            ingredients: refs.ingredients,
            units: refs.units,
            onChanged: () => setState(() {}),
          ),
        ),
        if (_linesError != null)
          Text(_linesError!, style: const TextStyle(color: PanelColors.danger)),
      ],
    );
  }
}

/// Views and replaces a variant's recipe.
class RecipeDialog extends StatefulWidget {
  const RecipeDialog({
    required this.outletId,
    required this.variant,
    super.key,
  });

  final int outletId;
  final Variant variant;

  @override
  State<RecipeDialog> createState() => _RecipeDialogState();
}

class _RecipeDialogState extends State<RecipeDialog> {
  final List<EditableLine> _lines = [];
  late final Future<StockRefs> _refs = _load();
  String? _error;
  bool _busy = false;

  /// Saving stays off until the current recipe is on screen: after a failed
  /// load the rows are empty, and saving them would wipe the recipe.
  bool _loaded = false;

  Future<StockRefs> _load() async {
    final api = context.read<AdminPanelApi>();
    final (refs, recipe) = await (
      StockRefs.load(api, widget.outletId),
      api.recipe(widget.variant.id),
    ).wait;
    _lines.addAll([
      for (final line in recipe)
        EditableLine(ingredientId: line.ingredientId, quantity: line.quantity),
    ]);
    if (mounted) setState(() => _loaded = true);
    return refs;
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final (recipe, error) = collectLines(_lines, allowEmpty: true);
    setState(() => _error = error);
    if (error != null) return;
    final api = context.read<AdminPanelApi>();
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => api.replaceRecipe(widget.variant.id, recipe),
      success: 'Рецепт збережено',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: 'Рецепт · ${widget.variant.name}',
      width: 560,
      busy: _busy,
      onSubmit: _loaded ? _submit : null,
      children: [
        const Text(
          'Скільки інгредієнтів списується зі складу за одну продану '
          'порцію. Старі чеки не зміняться: вони зберігають рецепт на '
          'момент продажу.',
          style: TextStyle(color: PanelColors.muted),
        ),
        _RefsBuilder(
          future: _refs,
          builder: (refs) => LinesEditor(
            lines: _lines,
            ingredients: refs.ingredients,
            units: refs.units,
            onChanged: () => setState(() {}),
          ),
        ),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: PanelColors.danger)),
      ],
    );
  }
}

/// The option groups a variant offers, and attaching more of the outlet's
/// groups to it. The backend has no detach yet, so attached groups are shown
/// read-only.
class VariantOptionsDialog extends StatefulWidget {
  const VariantOptionsDialog({
    required this.outletId,
    required this.variant,
    super.key,
  });

  final int outletId;
  final Variant variant;

  @override
  State<VariantOptionsDialog> createState() => _VariantOptionsDialogState();
}

class _VariantOptionsDialogState extends State<VariantOptionsDialog> {
  late final Future<(List<OptionGroup>, List<OptionGroup>)> _data = _load();
  final Set<int> _picked = {};
  bool _busy = false;

  Future<(List<OptionGroup>, List<OptionGroup>)> _load() {
    final api = context.read<AdminPanelApi>();
    return (
      api.variantOptions(widget.variant.id),
      api.optionGroups(widget.outletId),
    ).wait;
  }

  Future<void> _submit() async {
    final api = context.read<AdminPanelApi>();
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => api.attachOptionGroups(widget.variant.id, _picked.toList()),
      success: 'Опції прикріплено',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: 'Опції · ${widget.variant.name}',
      width: 560,
      busy: _busy,
      submitLabel: 'Прикріпити обрані',
      // Nothing ticked means nothing to attach: the button waits for a pick.
      onSubmit: _picked.isEmpty ? null : _submit,
      children: [
        FutureBuilder<(List<OptionGroup>, List<OptionGroup>)>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Не вдалося завантажити: ${snapshot.error}',
                style: const TextStyle(color: PanelColors.danger),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final (attached, all) = snapshot.requireData;
            final attachedIds = {for (final g in attached) g.id};
            final free = all.where((g) => !attachedIds.contains(g.id));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Вже доступні на касі',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (attached.isEmpty)
                  const Text(
                    'Жодної групи не прикріплено',
                    style: TextStyle(color: PanelColors.muted),
                  ),
                for (final group in attached) _AttachedGroup(group),
                const SizedBox(height: 16),
                const Text(
                  'Можна прикріпити',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                if (free.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Усі групи точки вже прикріплені',
                      style: TextStyle(color: PanelColors.muted),
                    ),
                  ),
                for (final group in free)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _picked.contains(group.id),
                    onChanged: (on) => setState(
                      () => (on ?? false)
                          ? _picked.add(group.id)
                          : _picked.remove(group.id),
                    ),
                    title: Text(group.name),
                    subtitle: Text(group.options.map((o) => o.name).join(', ')),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AttachedGroup extends StatelessWidget {
  const _AttachedGroup(this.group);

  final OptionGroup group;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                group.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              if (group.isRequired)
                const Pill('обов’язкова', color: PanelColors.warning),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final o in group.options)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    o.priceDelta.sign == 0
                        ? o.name
                        : '${o.name} +${formatMoney(o.priceDelta)}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RefsBuilder extends StatelessWidget {
  const _RefsBuilder({required this.future, required this.builder});

  final Future<StockRefs> future;
  final Widget Function(StockRefs refs) builder;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StockRefs>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text(
            'Не вдалося завантажити інгредієнти: ${snapshot.error}',
            style: const TextStyle(color: PanelColors.danger),
          );
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return builder(snapshot.requireData);
      },
    );
  }
}
