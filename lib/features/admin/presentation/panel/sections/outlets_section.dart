import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// The outlets as cards. Picking a card makes it the panel's outlet; only an
/// admin may create, rename or delete one.
class OutletsSection extends StatelessWidget {
  const OutletsSection({
    required this.outlets,
    required this.selected,
    required this.isAdmin,
    required this.onSelect,
    required this.onChanged,
    super.key,
  });

  final List<Outlet> outlets;
  final Outlet? selected;
  final bool isAdmin;
  final ValueChanged<Outlet> onSelect;
  final Future<void> Function() onChanged;

  Future<void> _create(BuildContext context) async {
    final api = context.read<AdminPanelApi>();
    final name = await askName(context, title: 'Нова точка');
    if (name == null || !context.mounted) return;
    final ok = await runAction(
      context,
      () => api.createOutlet(name),
      success: 'Точку «$name» створено',
    );
    if (ok) await onChanged();
  }

  Future<void> _rename(BuildContext context, Outlet outlet) async {
    final api = context.read<AdminPanelApi>();
    final name = await askName(
      context,
      title: 'Перейменувати точку',
      initial: outlet.name,
    );
    if (name == null || !context.mounted) return;
    final ok = await runAction(
      context,
      () => api.renameOutlet(outlet.id, name),
    );
    if (ok) await onChanged();
  }

  Future<void> _delete(BuildContext context, Outlet outlet) async {
    final api = context.read<AdminPanelApi>();
    final confirmed = await confirmDelete(
      context,
      title: 'Видалити точку?',
      message:
          'Точку «${outlet.name}» буде видалено. Якщо в неї є каталог, '
          'склад або зміни, сервер не дозволить її видалити.',
    );
    if (!confirmed || !context.mounted) return;
    final ok = await runAction(
      context,
      () => api.deleteOutlet(outlet.id),
      success: 'Точку видалено',
    );
    if (ok) await onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: sectionPaddingOf(context),
      child: PanelCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: 'Торгові точки',
              count: outlets.length,
              actions: [
                if (isAdmin)
                  FilledButton.icon(
                    onPressed: () => _create(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Нова точка'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: outlets.isEmpty
                  ? const EmptyState(
                      icon: Icons.storefront_outlined,
                      text: 'Точок ще немає',
                    )
                  : Tooltip(
                      message: 'Рядок обирає точку для панелі й каси',
                      waitDuration: const Duration(seconds: 1),
                      child: PanelTable(
                        columns: const [
                          PanelColumn('Назва', flex: 5),
                          PanelColumn('ID', numeric: true),
                          PanelColumn('', flex: 2, numeric: true),
                        ],
                        onTap: (i) => onSelect(outlets[i]),
                        rows: [
                          for (final o in outlets)
                            [
                              Text(
                                o.name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: o.id == selected?.id
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              Text(
                                '${o.id}',
                                style: const TextStyle(
                                  color: PanelColors.muted,
                                  fontFeatures: kTabular,
                                ),
                              ),
                              if (o.id == selected?.id)
                                const Pill('поточна', color: PanelColors.accent)
                              else
                                const SizedBox.shrink(),
                            ],
                        ],
                        trailing: (i) => RowMenu(
                          editLabel: 'Перейменувати',
                          onEdit: isAdmin
                              ? () => _rename(context, outlets[i])
                              : null,
                          onDelete: isAdmin
                              ? () => _delete(context, outlets[i])
                              : null,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
