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
    return ListView(
      padding: sectionPaddingOf(context),
      children: [
        SectionHeader(
          title: 'Торгові точки',
          subtitle: 'Оберіть точку, з якою працює панель і каса',
          actions: [
            if (isAdmin)
              FilledButton.icon(
                onPressed: () => _create(context),
                icon: const Icon(Icons.add),
                label: const Text('Нова точка'),
              ),
          ],
        ),
        const SizedBox(height: 20),
        if (outlets.isEmpty)
          const EmptyState(
            icon: Icons.storefront_outlined,
            text: 'Точок ще немає',
          ),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final outlet in outlets)
              _OutletCard(
                outlet: outlet,
                selected: outlet.id == selected?.id,
                onTap: () => onSelect(outlet),
                onRename: isAdmin ? () => _rename(context, outlet) : null,
                onDelete: isAdmin ? () => _delete(context, outlet) : null,
              ),
          ],
        ),
      ],
    );
  }
}

class _OutletCard extends StatelessWidget {
  const _OutletCard({
    required this.outlet,
    required this.selected,
    required this.onTap,
    this.onRename,
    this.onDelete,
  });

  final Outlet outlet;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      child: Material(
        color: PanelColors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? PanelColors.primary : PanelColors.border,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1E4DA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.storefront,
                    color: PanelColors.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        outlet.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (selected)
                        const Pill('Поточна', color: PanelColors.success)
                      else
                        Text(
                          'ID ${outlet.id}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: PanelColors.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                RowMenu(
                  onEdit: onRename,
                  onDelete: onDelete,
                  editLabel: 'Перейменувати',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
