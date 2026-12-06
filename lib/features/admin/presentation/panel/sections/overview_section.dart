import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/admin_panel_screen.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

class _Overview {
  const _Overview({
    required this.shift,
    required this.staff,
    required this.categories,
    required this.ingredients,
    required this.units,
    required this.optionGroups,
  });

  final CurrentShift? shift;
  final List<StaffMember> staff;
  final List<Category> categories;
  final List<Ingredient> ingredients;
  final List<Unit> units;
  final List<OptionGroup> optionGroups;
}

/// The outlet at a glance: the shift, the counts, and what runs low.
class OverviewSection extends StatefulWidget {
  const OverviewSection({
    required this.outlet,
    required this.onOpen,
    super.key,
  });

  final Outlet outlet;
  final ValueChanged<PanelSection> onOpen;

  @override
  State<OverviewSection> createState() => _OverviewSectionState();
}

class _OverviewSectionState extends State<OverviewSection> {
  late Future<_Overview> _future = _load();

  Future<_Overview> _load() async {
    final api = context.read<AdminPanelApi>();
    final id = widget.outlet.id;
    // Independent reads, so they run in parallel.
    final (shift, staff, categories, ingredients, units, groups) = await (
      api.currentShift(id),
      api.staff(id),
      api.categories(id),
      api.ingredients(id),
      api.units(),
      api.optionGroups(id),
    ).wait;
    return _Overview(
      shift: shift,
      staff: staff,
      categories: categories,
      ingredients: ingredients,
      units: units,
      optionGroups: groups,
    );
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return AsyncView<_Overview>(
      future: _future,
      onRetry: _reload,
      builder: (context, data) => _body(data),
    );
  }

  Widget _body(_Overview data) {
    final low = data.ingredients.where((i) => i.isLow).toList();
    final unitNames = {for (final u in data.units) u.id: u.name};
    final cashiers = data.staff
        .where((s) => s.role == StaffRole.cashier)
        .length;
    return ListView(
      padding: sectionPaddingOf(context),
      children: [
        _ShiftBanner(
          shift: data.shift,
          staff: data.staff,
          onOpen: () => widget.onOpen(PanelSection.shifts),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _StatCard(
              icon: Icons.badge_outlined,
              label: 'Персонал',
              value: '${data.staff.length}',
              hint: 'з них касирів: $cashiers',
              onTap: () => widget.onOpen(PanelSection.staff),
            ),
            _StatCard(
              icon: Icons.local_cafe_outlined,
              label: 'Категорії',
              value: '${data.categories.length}',
              hint: 'у каталозі точки',
              onTap: () => widget.onOpen(PanelSection.catalog),
            ),
            _StatCard(
              icon: Icons.inventory_2_outlined,
              label: 'Інгредієнти',
              value: '${data.ingredients.length}',
              hint: low.isEmpty ? 'усе в нормі' : 'закінчуються: ${low.length}',
              warn: low.isNotEmpty,
              onTap: () => widget.onOpen(PanelSection.stock),
            ),
            _StatCard(
              icon: Icons.tune,
              label: 'Групи опцій',
              value: '${data.optionGroups.length}',
              hint: 'молоко, сиропи, додатки',
              onTap: () => widget.onOpen(PanelSection.options),
            ),
          ],
        ),
        const SizedBox(height: 20),
        PanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: 'Закінчується на складі',
                subtitle: 'Залишок нижче порога або вже від’ємний',
                actions: [
                  TextButton(
                    onPressed: () => widget.onOpen(PanelSection.stock),
                    child: const Text('Відкрити склад'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (low.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        color: PanelColors.success,
                      ),
                      SizedBox(width: 10),
                      Text('Усі залишки в нормі'),
                    ],
                  ),
                )
              else
                for (final i in low)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.warning_amber_rounded,
                      color: PanelColors.warning,
                    ),
                    title: Text(i.name),
                    trailing: Text(
                      '${i.quantity} ${unitNames[i.unitId] ?? ''}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: i.quantity.sign < 0
                            ? PanelColors.danger
                            : PanelColors.warning,
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ShiftBanner extends StatelessWidget {
  const _ShiftBanner({
    required this.shift,
    required this.staff,
    required this.onOpen,
  });

  final CurrentShift? shift;
  final List<StaffMember> staff;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final shift = this.shift;
    final open = shift != null;
    final cashier = open
        ? staff.where((s) => s.id == shift.openedBy).firstOrNull?.fullName
        : null;
    final details = open
        ? 'З ${DateFormat('dd.MM.yyyy HH:mm').format(shift.openedAt)}'
              '${cashier == null ? '' : ' · відкрив(ла) $cashier'}'
        : 'Касир відкриває зміну на касі перед першим продажем';
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6F4E37), Color(0xFF3E2A20)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              open ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  open ? 'Зміна №${shift.id} відкрита' : 'Зміну не відкрито',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  details,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
                ),
              ],
            ),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
            ),
            onPressed: onOpen,
            child: const Text('Історія змін'),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.hint,
    required this.onTap,
    this.warn = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String hint;
  final VoidCallback onTap;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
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
              border: Border.all(color: PanelColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: PanelColors.accent),
                    const SizedBox(width: 8),
                    Text(
                      label,
                      style: const TextStyle(color: PanelColors.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: PanelColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hint,
                  style: TextStyle(
                    fontSize: 12,
                    color: warn ? PanelColors.warning : PanelColors.muted,
                    fontWeight: warn ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
