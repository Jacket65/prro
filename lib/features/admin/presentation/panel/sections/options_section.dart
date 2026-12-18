import 'package:decimal/decimal.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/catalog_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// The outlet's option groups (milk, syrups, extras) and their surcharges.
/// A group reaches the till once it is attached to a variant in the catalog.
class OptionsSection extends StatefulWidget {
  const OptionsSection({required this.outlet, super.key});

  final Outlet outlet;

  @override
  State<OptionsSection> createState() => _OptionsSectionState();
}

class _OptionsSectionState extends State<OptionsSection> {
  late Future<List<OptionGroup>> _future = _load();

  Future<List<OptionGroup>> _load() =>
      context.read<AdminPanelApi>().optionGroups(widget.outlet.id);

  void _reload() => setState(() => _future = _load());

  Future<void> _create() async {
    final saved = await showCatalogDialog(
      context,
      _GroupDialog(outletId: widget.outlet.id),
    );
    if (saved) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<OptionGroup>>(
      future: _future,
      onRetry: _reload,
      builder: (context, groups) => Padding(
        padding: sectionPaddingOf(context),
        child: PanelCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: 'Групи опцій',
                count: groups.length,
                actions: [
                  const Tooltip(
                    message:
                        'Група з’явиться на касі, коли її прикріпити до '
                        'варіації в каталозі (кнопка «Опції»)',
                    child: Icon(
                      Icons.info_outline,
                      size: 18,
                      color: PanelColors.muted,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _create,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Нова група'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: groups.isEmpty
                    ? const EmptyState(
                        icon: Icons.tune,
                        text:
                            'Груп опцій ще немає. Група означає вибір на касі: '
                            'молоко, сироп, додатки.',
                      )
                    : PanelTable(
                        columns: const [
                          PanelColumn('Група', flex: 3),
                          PanelColumn('Вибір', flex: 3),
                          PanelColumn('Опції та доплати', flex: 8),
                        ],
                        rows: [for (final g in groups) _row(g)],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _row(OptionGroup group) => [
    Text(group.name, style: const TextStyle(fontWeight: FontWeight.w600)),
    Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        Pill(
          group.selectionType == SelectionType.single ? 'одна' : 'кілька',
          color: PanelColors.muted,
        ),
        if (group.isRequired)
          const Pill('обов’язкова', color: PanelColors.warning),
      ],
    ),
    Text.rich(
      TextSpan(
        children: [
          for (final (i, o) in group.options.indexed) ...[
            if (i > 0) const TextSpan(text: '  ·  '),
            TextSpan(
              text: o.isDefault ? '★ ${o.name}' : o.name,
              style: TextStyle(
                fontWeight: o.isDefault ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            if (o.priceDelta.sign != 0)
              TextSpan(
                text: ' +${formatMoney(o.priceDelta)}',
                style: const TextStyle(
                  color: PanelColors.accent,
                  fontWeight: FontWeight.w600,
                  fontFeatures: kTabular,
                ),
              ),
          ],
        ],
      ),
    ),
  ];
}

class _OptionRow {
  final name = TextEditingController();
  final price = TextEditingController(text: '0');

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

class _GroupDialog extends StatefulWidget {
  const _GroupDialog({required this.outletId});

  final int outletId;

  @override
  State<_GroupDialog> createState() => _GroupDialogState();
}

class _GroupDialogState extends State<_GroupDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _options = [_OptionRow(), _OptionRow()];
  SelectionType _type = SelectionType.single;
  bool _required = false;
  int? _default;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    for (final row in _options) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final api = context.read<AdminPanelApi>();
    final options = [
      for (final (index, row) in _options.indexed)
        OptionDraft(
          name: row.name.text.trim(),
          priceDelta: parseInput(row.price.text) ?? Decimal.zero,
          isDefault: index == _default,
        ),
    ];
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => api.createOptionGroup(
        widget.outletId,
        name: _name.text.trim(),
        selectionType: _type,
        isRequired: _required,
        options: options,
      ),
      success: 'Групу створено',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: 'Нова група опцій',
      formKey: _formKey,
      width: 560,
      busy: _busy,
      onSubmit: _submit,
      children: [
        TextFormField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Назва групи',
            hintText: 'Напр. «Молоко» або «Сиропи»',
          ),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Вкажіть назву' : null,
        ),
        SegmentedButton<SelectionType>(
          segments: const [
            ButtonSegment(
              value: SelectionType.single,
              label: Text('Одна на вибір'),
            ),
            ButtonSegment(value: SelectionType.multi, label: Text('Кілька')),
          ],
          selected: {_type},
          onSelectionChanged: (s) => setState(() => _type = s.first),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _required,
          onChanged: (v) => setState(() => _required = v),
          title: const Text('Обов’язкова'),
          subtitle: const Text('Каса не продасть напій без вибору з групи'),
        ),
        const Text(
          'Опції (зірочкою позначено вибір за замовчуванням)',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final (index, row) in _options.indexed)
          Row(
            key: ObjectKey(row),
            children: [
              IconButton(
                tooltip: 'За замовчуванням',
                onPressed: () =>
                    setState(() => _default = _default == index ? null : index),
                icon: Icon(
                  _default == index ? Icons.star_rounded : Icons.star_border,
                  color: PanelColors.accent,
                ),
              ),
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: row.name,
                  decoration: const InputDecoration(labelText: 'Назва опції'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Вкажіть назву' : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: row.price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Доплата',
                    prefixText: '+ ',
                    suffixText: '₴',
                  ),
                  validator: (v) {
                    final price = parseInput(v ?? '');
                    return price == null || price.sign < 0
                        ? 'Некоректно'
                        : null;
                  },
                ),
              ),
              IconButton(
                tooltip: 'Прибрати',
                onPressed: _options.length <= 1
                    ? null
                    : () => setState(() {
                        _options.removeAt(index).dispose();
                        if (_default == index) _default = null;
                        if (_default != null && _default! > index) {
                          _default = _default! - 1;
                        }
                      }),
                icon: const Icon(Icons.close, color: PanelColors.muted),
              ),
            ],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _options.add(_OptionRow())),
            icon: const Icon(Icons.add),
            label: const Text('Ще опція'),
          ),
        ),
      ],
    );
  }
}
