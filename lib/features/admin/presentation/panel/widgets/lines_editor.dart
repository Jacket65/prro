import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// One editable "ingredient × quantity" row. The parent owns the list, so the
/// same rows serve a recipe and a goods receipt.
class EditableLine {
  EditableLine({this.ingredientId, Decimal? quantity})
    : quantity = TextEditingController(text: quantity?.toString() ?? '');

  int? ingredientId;
  final TextEditingController quantity;

  void dispose() => quantity.dispose();
}

/// Checks the rows and turns them into [RecipeLine]s. Returns the error to
/// show instead when a row is incomplete or an ingredient repeats (the backend
/// rejects duplicates).
(List<RecipeLine>, String?) collectLines(
  List<EditableLine> lines, {
  bool allowEmpty = false,
}) {
  if (lines.isEmpty && !allowEmpty) {
    return (const [], 'Додайте хоча б один інгредієнт');
  }
  final result = <RecipeLine>[];
  final seen = <int>{};
  for (final line in lines) {
    final id = line.ingredientId;
    final qty = parseInput(line.quantity.text);
    if (id == null) return (const [], 'Оберіть інгредієнт у кожному рядку');
    if (qty == null || qty <= Decimal.zero) {
      return (const [], 'Кількість має бути більшою за нуль');
    }
    if (!seen.add(id)) return (const [], 'Інгредієнт повторюється');
    result.add(RecipeLine(ingredientId: id, quantity: qty));
  }
  return (result, null);
}

class LinesEditor extends StatelessWidget {
  const LinesEditor({
    required this.lines,
    required this.ingredients,
    required this.units,
    required this.onChanged,
    this.addLabel = 'Додати інгредієнт',
    super.key,
  });

  final List<EditableLine> lines;
  final List<Ingredient> ingredients;
  final Map<int, String> units;

  /// Called after a row is added, removed or re-pointed; the parent rebuilds.
  final VoidCallback onChanged;
  final String addLabel;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final i in ingredients) i.id: i};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in lines)
          Padding(
            // Keyed by the row, so removing one does not hand its dropdown
            // state to the next.
            key: ObjectKey(line),
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<int>(
                    initialValue: line.ingredientId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Інгредієнт'),
                    items: [
                      for (final i in ingredients)
                        DropdownMenuItem(
                          value: i.id,
                          child: Text(i.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (id) {
                      line.ingredientId = id;
                      onChanged();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: line.quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Кількість',
                      suffixText: units[byId[line.ingredientId]?.unitId] ?? '',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Прибрати рядок',
                  onPressed: () {
                    lines.remove(line);
                    line.dispose();
                    onChanged();
                  },
                  icon: const Icon(Icons.close, color: PanelColors.muted),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              lines.add(EditableLine());
              onChanged();
            },
            icon: const Icon(Icons.add),
            label: Text(addLabel),
          ),
        ),
      ],
    );
  }
}
