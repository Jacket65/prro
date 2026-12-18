import 'package:decimal/decimal.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/catalog_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/lines_editor.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// The outlet's ingredients with their stock, and the goods receipt.
class StockSection extends StatefulWidget {
  const StockSection({required this.outlet, super.key});

  final Outlet outlet;

  @override
  State<StockSection> createState() => _StockSectionState();
}

class _StockSectionState extends State<StockSection> {
  late Future<StockRefs> _future = _load();
  String _filter = '';
  bool _onlyLow = false;

  Future<StockRefs> _load() =>
      StockRefs.load(context.read<AdminPanelApi>(), widget.outlet.id);

  void _reload() => setState(() => _future = _load());

  Future<void> _edit(StockRefs refs, [Ingredient? ingredient]) async {
    final saved = await showCatalogDialog(
      context,
      _IngredientDialog(
        outletId: widget.outlet.id,
        units: refs.units,
        ingredient: ingredient,
      ),
    );
    if (saved) _reload();
  }

  Future<void> _receive(StockRefs refs) async {
    final saved = await showCatalogDialog(
      context,
      _ReceiptDialog(outletId: widget.outlet.id, refs: refs),
    );
    if (saved) _reload();
  }

  Future<void> _delete(Ingredient ingredient) async {
    final api = context.read<AdminPanelApi>();
    final confirmed = await confirmDelete(
      context,
      title: 'Видалити інгредієнт?',
      message:
          '«${ingredient.name}» буде видалено. Якщо він є в рецептах, '
          'сервер не дозволить видалення.',
    );
    if (!confirmed || !mounted) return;
    final ok = await runAction(
      context,
      () => api.deleteIngredient(ingredient.id),
      success: 'Інгредієнт видалено',
    );
    if (ok) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<StockRefs>(
      future: _future,
      onRetry: _reload,
      builder: (context, refs) {
        final query = _filter.toLowerCase();
        final rows =
            refs.ingredients
                .where((i) => i.name.toLowerCase().contains(query))
                .where((i) => !_onlyLow || i.isLow)
                .toList()
              ..sort((a, b) => a.name.compareTo(b.name));
        final lowCount = refs.ingredients.where((i) => i.isLow).length;
        return LayoutBuilder(
          builder: (context, constraints) {
            // Portrait tablet: threshold and cost move under the name.
            final compact = constraints.maxWidth < kSplitWidth;
            return _table(refs, rows, lowCount, compact, constraints.maxWidth);
          },
        );
      },
    );
  }

  /// An empty stock, an empty "running out" filter and a search with no
  /// match are three different answers.
  Widget _emptyState(StockRefs refs) {
    if (refs.ingredients.isEmpty) {
      return EmptyState(
        icon: Icons.inventory_2_outlined,
        text:
            'На складі ще немає інгредієнтів. Додайте перший, щоб вести '
            'залишки й рецепти.',
        action: FilledButton.icon(
          onPressed: () => _edit(refs),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Додати інгредієнт'),
        ),
      );
    }
    if (_onlyLow && _filter.trim().isEmpty) {
      return const EmptyState(
        icon: Icons.check_circle_outline,
        text: 'Усі залишки вище порога',
      );
    }
    return const EmptyState(icon: Icons.search_off, text: 'Нічого не знайдено');
  }

  Widget _table(
    StockRefs refs,
    List<Ingredient> rows,
    int lowCount,
    bool compact,
    double width,
  ) {
    return Padding(
      padding: sectionPadding(width),
      child: PanelCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: 'Інгредієнти',
              count: refs.ingredients.length,
              actions: [
                OutlinedButton.icon(
                  onPressed: () => _edit(refs),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Інгредієнт'),
                ),
                Tooltip(
                  message:
                      'Залишок змінюється лише рухами складу: продажами й '
                      'приходами',
                  child: FilledButton.icon(
                    onPressed: refs.ingredients.isEmpty
                        ? null
                        : () => _receive(refs),
                    icon: const Icon(Icons.move_to_inbox_outlined, size: 18),
                    label: const Text('Прихід товару'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _filter = v),
                    decoration: const InputDecoration(
                      hintText: 'Пошук інгредієнта',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FilterChip(
                  selected: _onlyLow,
                  onSelected: (v) => setState(() => _onlyLow = v),
                  avatar: const Icon(Icons.warning_amber_rounded, size: 18),
                  label: Text('Закінчуються ($lowCount)'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _HeaderRow(compact: compact),
            const Divider(),
            Expanded(
              child: rows.isEmpty
                  ? _emptyState(refs)
                  : ListView.separated(
                      itemCount: rows.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (context, index) {
                        final i = rows[index];
                        return _IngredientRow(
                          ingredient: i,
                          unit: refs.units[i.unitId] ?? '',
                          compact: compact,
                          onEdit: () => _edit(refs, i),
                          onDelete: () => _delete(i),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

const _muted = TextStyle(fontSize: 12, color: PanelColors.muted);

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          const Expanded(flex: 4, child: Text('НАЗВА', style: _muted)),
          const Expanded(flex: 3, child: Text('ЗАЛИШОК', style: _muted)),
          if (!compact) ...const [
            Expanded(flex: 2, child: Text('ПОРІГ', style: _muted)),
            Expanded(flex: 2, child: Text('СОБІВАРТІСТЬ', style: _muted)),
          ],
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    required this.ingredient,
    required this.unit,
    required this.compact,
    required this.onEdit,
    required this.onDelete,
  });

  final Ingredient ingredient;
  final String unit;
  final bool compact;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final i = ingredient;
    final negative = i.quantity.sign < 0;
    final color = negative
        ? PanelColors.danger
        : i.isLow
        ? PanelColors.warning
        : PanelColors.text;
    final threshold = i.minStockAlert == null
        ? 'не задано'
        : '${i.minStockAlert} $unit';
    final cost = '${i.costPerUnit} ₴ / $unit';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  i.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (compact)
                  Text(
                    'поріг $threshold · $cost',
                    style: const TextStyle(
                      fontSize: 12,
                      color: PanelColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${i.quantity} $unit',
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
                if (i.isLow) Pill(negative ? 'мінус' : 'мало', color: color),
              ],
            ),
          ),
          if (!compact) ...[
            Expanded(
              flex: 2,
              child: Text(
                threshold,
                style: const TextStyle(color: PanelColors.muted),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                cost,
                style: const TextStyle(color: PanelColors.muted),
              ),
            ),
          ],
          SizedBox(
            width: 48,
            child: RowMenu(onEdit: onEdit, onDelete: onDelete),
          ),
        ],
      ),
    );
  }
}

class _IngredientDialog extends StatefulWidget {
  const _IngredientDialog({
    required this.outletId,
    required this.units,
    this.ingredient,
  });

  final int outletId;
  final Map<int, String> units;
  final Ingredient? ingredient;

  @override
  State<_IngredientDialog> createState() => _IngredientDialogState();
}

class _IngredientDialogState extends State<_IngredientDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.ingredient?.name);
  late final _cost = TextEditingController(
    text: widget.ingredient?.costPerUnit.toString(),
  );
  final _quantity = TextEditingController();
  late final _alert = TextEditingController(
    text: widget.ingredient?.minStockAlert?.toString(),
  );
  late int? _unitId = widget.ingredient?.unitId;
  bool _busy = false;

  bool get _isNew => widget.ingredient == null;

  @override
  void dispose() {
    _name.dispose();
    _cost.dispose();
    _quantity.dispose();
    _alert.dispose();
    super.dispose();
  }

  String? _decimalRule(String? value, {bool optional = false}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return optional ? null : 'Вкажіть значення';
    final parsed = parseInput(text);
    return parsed == null || parsed.sign < 0 ? 'Некоректне число' : null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final api = context.read<AdminPanelApi>();
    final ingredient = widget.ingredient;
    final alert = parseInput(_alert.text);
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => ingredient == null
          ? api.createIngredient(
              widget.outletId,
              name: _name.text.trim(),
              unitId: _unitId!,
              costPerUnit: parseInput(_cost.text)!,
              quantity: parseInput(_quantity.text) ?? Decimal.zero,
              minStockAlert: alert,
            )
          : api.updateIngredient(
              ingredient.id,
              name: _name.text.trim(),
              unitId: _unitId!,
              costPerUnit: parseInput(_cost.text)!,
              minStockAlert: alert,
            ),
      success: _isNew ? 'Інгредієнт додано' : 'Зміни збережено',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.units[_unitId] ?? '';
    return FormDialog(
      title: _isNew ? 'Новий інгредієнт' : 'Редагувати інгредієнт',
      formKey: _formKey,
      busy: _busy,
      onSubmit: _submit,
      children: [
        TextFormField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Назва'),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Вкажіть назву' : null,
        ),
        DropdownButtonFormField<int>(
          initialValue: _unitId,
          decoration: const InputDecoration(labelText: 'Одиниця виміру'),
          items: [
            for (final entry in widget.units.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (v) => setState(() => _unitId = v),
          validator: (v) => v == null ? 'Оберіть одиницю' : null,
        ),
        TextFormField(
          controller: _cost,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Собівартість за одиницю',
            suffixText: unit.isEmpty ? '₴' : '₴ / $unit',
          ),
          validator: _decimalRule,
        ),
        if (_isNew)
          TextFormField(
            controller: _quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Початковий залишок',
              suffixText: unit,
              helperText: 'Запишеться як прихід на склад',
            ),
            validator: (v) => _decimalRule(v, optional: true),
          ),
        TextFormField(
          controller: _alert,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Поріг «закінчується»',
            suffixText: unit,
            helperText: 'Необов’язково',
          ),
          validator: (v) => _decimalRule(v, optional: true),
        ),
      ],
    );
  }
}

class _ReceiptDialog extends StatefulWidget {
  const _ReceiptDialog({required this.outletId, required this.refs});

  final int outletId;
  final StockRefs refs;

  @override
  State<_ReceiptDialog> createState() => _ReceiptDialogState();
}

class _ReceiptDialogState extends State<_ReceiptDialog> {
  final _lines = [EditableLine()];
  final _note = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final (items, error) = collectLines(_lines);
    setState(() => _error = error);
    if (error != null) return;
    final api = context.read<AdminPanelApi>();
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => api.receiveStock(widget.outletId, items, note: _note.text.trim()),
      success: 'Прихід проведено',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: 'Прихід товару',
      width: 560,
      busy: _busy,
      submitLabel: 'Провести прихід',
      onSubmit: _submit,
      children: [
        LinesEditor(
          lines: _lines,
          ingredients: widget.refs.ingredients,
          units: widget.refs.units,
          addLabel: 'Ще позиція',
          onChanged: () => setState(() {}),
        ),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: PanelColors.danger)),
        TextField(
          controller: _note,
          maxLength: 255,
          decoration: const InputDecoration(
            labelText: 'Примітка',
            hintText: 'Напр. накладна №123 від постачальника',
          ),
        ),
      ],
    );
  }
}
