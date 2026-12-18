import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/data/outlet_scope.dart';
import 'package:prro/core/di/di.dart';
import 'package:prro/core/domain/repositories/order_history_repository_i.dart';
import 'package:prro/core/router/app_router.gr.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/domain/repositories/menu_repository_i.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/catalog_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_categories_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_items_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_qr_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/stop_list_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/venue_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/options_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/outlets_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/overview_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/shifts_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/staff_section.dart';
import 'package:prro/features/admin/presentation/panel/sections/stock_section.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';
import 'package:prro/features/auth/domain/entities/auth_user.dart';
import 'package:prro/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:prro/features/auth/presentation/bloc/auth_event.dart';
import 'package:prro/features/auth/presentation/bloc/auth_state.dart';

/// A collapsible block of the sidebar that holds several sections.
enum PanelGroup {
  menu('Меню', Icons.menu_book_outlined);

  const PanelGroup(this.label, this.icon);

  final String label;
  final IconData icon;

  List<PanelSection> get sections =>
      PanelSection.values.where((s) => s.group == this).toList();
}

enum PanelSection {
  overview('Огляд', Icons.space_dashboard_outlined),
  outlets('Точки', Icons.storefront_outlined),
  staff('Персонал', Icons.badge_outlined),
  catalog('Каталог', Icons.local_cafe_outlined),
  stock('Склад', Icons.inventory_2_outlined),
  options('Опції', Icons.tune),
  shifts('Зміни і чеки', Icons.receipt_long_outlined),
  menuItems('Позиції', Icons.restaurant_menu, group: PanelGroup.menu),
  menuCategories('Категорії', Icons.folder_outlined, group: PanelGroup.menu),
  stopList(
    'Стоп-лист',
    Icons.do_not_disturb_on_outlined,
    group: PanelGroup.menu,
  ),
  venue('Заклад', Icons.place_outlined, group: PanelGroup.menu),
  menuQr('QR-код', Icons.qr_code_2, group: PanelGroup.menu);

  const PanelSection(this.label, this.icon, {this.group});

  final String label;
  final IconData icon;
  final PanelGroup? group;

  /// The header title: a grouped section names its group too.
  String get title {
    final group = this.group;
    return group == null ? label : '${group.label} · $label';
  }
}

/// The admin panel: a sidebar with the sections, a header with the outlet
/// picker and the switch to the till, and the selected section's content.
@RoutePage(name: 'AdminRoute')
class AdminPanelScreen extends StatelessWidget {
  const AdminPanelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider(create: (_) => getIt<AdminPanelApi>()),
        RepositoryProvider(create: (_) => getIt<OrderHistoryRepositoryI>()),
        RepositoryProvider(create: (_) => getIt<OutletSession>()),
        RepositoryProvider(create: (_) => getIt<MenuRepositoryI>()),
      ],
      child: Theme(
        data: panelTheme(Theme.of(context)),
        child: const _AdminPanel(),
      ),
    );
  }
}

class _AdminPanel extends StatefulWidget {
  const _AdminPanel();

  @override
  State<_AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<_AdminPanel> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  PanelSection _section = PanelSection.overview;

  /// The sidebar groups that are expanded.
  final Set<PanelGroup> _openGroups = {};
  List<Outlet> _outlets = const [];
  Outlet? _outlet;
  Object? _error;
  bool _loading = true;

  /// The picked outlet's open shift, shown as a badge in the header.
  Future<CurrentShift?>? _shift;

  @override
  void initState() {
    super.initState();
    unawaited(_loadOutlets());
  }

  /// Reloads the outlet list and keeps the current pick when it still exists.
  /// The first pick is the session's outlet, the one the till would use.
  Future<void> _loadOutlets() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final outlets = await context.read<AdminPanelApi>().outlets();
      if (!mounted) return;
      final wanted = _outlet?.id ?? context.read<OutletSession>().idOrNull();
      setState(() {
        _outlets = outlets;
        _loading = false;
      });
      _pickOutlet(
        outlets.where((o) => o.id == wanted).firstOrNull ?? outlets.firstOrNull,
      );
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _pickOutlet(Outlet? outlet) => setState(() {
    _outlet = outlet;
    _shift = outlet == null
        ? null
        : context.read<AdminPanelApi>().currentShift(outlet.id);
  });

  /// Selecting a section also opens its group, so the pick stays visible.
  void _select(PanelSection section) => setState(() {
    _section = section;
    final group = section.group;
    if (group != null) _openGroups.add(group);
  });

  void _toggleGroup(PanelGroup group) => setState(() {
    if (!_openGroups.remove(group)) _openGroups.add(group);
  });

  /// Opens the till on the outlet picked here.
  Future<void> _openTill() async {
    final outlet = _outlet;
    if (outlet != null) await context.read<OutletSession>().set(outlet.id);
    if (!mounted) return;
    await context.router.replace(const SellerRoute());
  }

  @override
  Widget build(BuildContext context) {
    final user = switch (context.watch<AuthBloc>().state) {
      AuthAuthenticated(:final user) => user,
      _ => null,
    };
    final isAdmin = user?.role == UserRole.admin;
    final width = MediaQuery.sizeOf(context).width;
    // A phone has no room for a rail: the sidebar becomes a drawer.
    final phone = width < kPhoneWidth;
    Widget sidebar({required bool compact}) => _Sidebar(
      compact: compact,
      selected: _section,
      openGroups: _openGroups,
      user: user,
      onSelect: (section) {
        _select(section);
        if (phone) _scaffoldKey.currentState?.closeDrawer();
      },
      onToggleGroup: _toggleGroup,
      onLogout: () => context.read<AuthBloc>().add(const AuthLogoutRequested()),
    );
    final main = Column(
      children: [
        _Header(
          phone: phone,
          section: _section,
          outlets: _outlets,
          outlet: _outlet,
          shift: _shift,
          onOutlet: _pickOutlet,
          onOpenTill: _openTill,
          onMenu: phone ? () => _scaffoldKey.currentState?.openDrawer() : null,
        ),
        Expanded(child: _content(isAdmin: isAdmin)),
      ],
    );
    return Scaffold(
      key: _scaffoldKey,
      drawer: phone
          ? Drawer(
              width: 280,
              backgroundColor: PanelColors.sidebar,
              shape: const RoundedRectangleBorder(),
              child: sidebar(compact: false),
            )
          : null,
      body: phone
          ? main
          : Row(
              children: [
                sidebar(compact: width < 1100),
                Expanded(child: main),
              ],
            ),
    );
  }

  Widget _content({required bool isAdmin}) {
    if (_loading && _outlets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ErrorState(error: _error!, onRetry: _loadOutlets);
    }
    final outlet = _outlet;
    if (_section == PanelSection.outlets) {
      return OutletsSection(
        outlets: _outlets,
        selected: outlet,
        isAdmin: isAdmin,
        onSelect: _pickOutlet,
        onChanged: _loadOutlets,
      );
    }
    if (outlet == null) {
      return EmptyState(
        icon: Icons.storefront_outlined,
        text: 'Немає жодної точки. Створіть її у розділі «Точки».',
        action: FilledButton(
          onPressed: () => setState(() => _section = PanelSection.outlets),
          child: const Text('До точок'),
        ),
      );
    }
    // A new key per outlet drops the section's state, so it reloads.
    final key = ValueKey('${_section.name}-${outlet.id}');
    return switch (_section) {
      PanelSection.overview => OverviewSection(
        key: key,
        outlet: outlet,
        onOpenStock: () => setState(() => _section = PanelSection.stock),
      ),
      PanelSection.staff => StaffSection(
        key: key,
        outlet: outlet,
        isAdmin: isAdmin,
      ),
      PanelSection.catalog => CatalogSection(key: key, outlet: outlet),
      PanelSection.stock => StockSection(key: key, outlet: outlet),
      PanelSection.options => OptionsSection(key: key, outlet: outlet),
      PanelSection.shifts => ShiftsSection(key: key, outlet: outlet),
      PanelSection.menuItems => MenuItemsSection(key: key, outlet: outlet),
      PanelSection.menuCategories => MenuCategoriesSection(
        key: key,
        outlet: outlet,
      ),
      PanelSection.stopList => StopListSection(key: key, outlet: outlet),
      PanelSection.venue => VenueSection(key: key, outlet: outlet),
      PanelSection.menuQr => MenuQrSection(key: key, outlet: outlet),
      PanelSection.outlets => const SizedBox.shrink(),
    };
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.compact,
    required this.selected,
    required this.openGroups,
    required this.user,
    required this.onSelect,
    required this.onToggleGroup,
    required this.onLogout,
  });

  final bool compact;
  final PanelSection selected;
  final Set<PanelGroup> openGroups;
  final AuthUser? user;
  final ValueChanged<PanelSection> onSelect;
  final ValueChanged<PanelGroup> onToggleGroup;
  final VoidCallback onLogout;

  /// Ungrouped sections in order; a group is drawn where its first section
  /// stands, followed by its sections when it is open.
  List<Widget> _items() {
    final items = <Widget>[];
    final drawn = <PanelGroup>{};
    for (final section in PanelSection.values) {
      final group = section.group;
      if (group == null) {
        items.add(
          _NavItem(
            label: section.label,
            icon: section.icon,
            compact: compact,
            selected: section == selected,
            onTap: () => onSelect(section),
          ),
        );
        continue;
      }
      if (!drawn.add(group)) continue;
      final open = openGroups.contains(group);
      items.add(
        _NavItem(
          label: group.label,
          icon: group.icon,
          compact: compact,
          // A closed group lights up when it hides the selected section.
          selected: !open && selected.group == group,
          expanded: open,
          onTap: () => onToggleGroup(group),
        ),
      );
      if (open) {
        for (final child in group.sections) {
          items.add(
            _NavItem(
              label: child.label,
              icon: child.icon,
              compact: compact,
              nested: true,
              selected: child == selected,
              onTap: () => onSelect(child),
            ),
          );
        }
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: compact ? 76 : 248,
      color: PanelColors.sidebar,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The brand is the name in type: there is no logo yet (see
            // DESIGN.md), and none is invented here.
            Padding(
              padding: EdgeInsets.fromLTRB(compact ? 4 : 24, 18, 4, 18),
              child: compact
                  ? const Text(
                      'Coffee\nBeans',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: PanelColors.sidebarText,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        height: 1.15,
                      ),
                    )
                  : const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Coffee Beans',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: PanelColors.sidebarText,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        Text(
                          'Адмін-панель',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: PanelColors.sidebarMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
            ),
            Expanded(
              child: ListView(padding: EdgeInsets.zero, children: _items()),
            ),
            const Divider(color: Color(0x22FFFFFF)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: compact
                  ? IconButton(
                      tooltip: 'Вийти',
                      onPressed: onLogout,
                      icon: const Icon(
                        Icons.logout,
                        color: PanelColors.sidebarMuted,
                      ),
                    )
                  : Row(
                      children: [
                        InitialsAvatar(user?.username ?? '', size: 36),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.username ?? 'Невідомий користувач',
                                style: const TextStyle(
                                  color: PanelColors.sidebarText,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                StaffRole.parse(user?.role.name).label,
                                style: const TextStyle(
                                  color: PanelColors.sidebarMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Вийти',
                          onPressed: onLogout,
                          icon: const Icon(
                            Icons.logout,
                            color: PanelColors.sidebarMuted,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One sidebar row: a section, or a group header when [expanded] is set (it
/// then shows a chevron). A [nested] row is a group's section: indented in the
/// wide sidebar, a smaller icon in the compact rail.
class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.compact,
    required this.selected,
    required this.onTap,
    this.nested = false,
    this.expanded,
  });

  final String label;
  final IconData icon;
  final bool compact;
  final bool selected;
  final VoidCallback onTap;
  final bool nested;

  /// Non-null for a group header: whether the group is open.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : PanelColors.sidebarMuted;
    final expanded = this.expanded;
    final item = Material(
      color: selected
          ? PanelColors.accent.withValues(alpha: 0.22)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 0 : (nested ? 30 : 12),
            0,
            compact ? 0 : (expanded == null ? 12 : 6),
            0,
          ),
          // A 44 px row: the smallest comfortable touch target.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              mainAxisAlignment: compact
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                Icon(
                  icon,
                  size: nested ? 18 : 20,
                  color: selected ? const Color(0xFF5CD6A0) : color,
                ),
                if (compact && expanded != null)
                  Icon(
                    expanded ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                    size: 16,
                    color: PanelColors.sidebarMuted,
                  ),
                if (!compact) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontSize: nested ? 13.5 : null,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (expanded != null)
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: PanelColors.sidebarMuted,
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: compact ? Tooltip(message: label, child: item) : item,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.phone,
    required this.section,
    required this.outlets,
    required this.outlet,
    required this.shift,
    required this.onOutlet,
    required this.onOpenTill,
    this.onMenu,
  });

  /// Two rows instead of one: a phone cannot fit the title, the outlet
  /// picker, the shift badge and the till button side by side.
  final bool phone;
  final PanelSection section;
  final List<Outlet> outlets;
  final Outlet? outlet;
  final Future<CurrentShift?>? shift;
  final ValueChanged<Outlet> onOutlet;
  final VoidCallback onOpenTill;

  /// Opens the sidebar drawer (phone only).
  final VoidCallback? onMenu;

  Widget _title() => Text(
    section.title,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: PanelColors.text,
    ),
  );

  Widget _outletPicker({required double maxNameWidth}) {
    return PopupMenuButton<Outlet>(
      tooltip: 'Обрати точку',
      enabled: outlets.isNotEmpty,
      onSelected: onOutlet,
      // Material caps a menu at 280 px by default, narrower than a long
      // outlet name.
      constraints: const BoxConstraints(minWidth: 240, maxWidth: 420),
      itemBuilder: (_) => [
        for (final o in outlets)
          PopupMenuItem(
            value: o,
            child: Row(
              children: [
                Icon(
                  o.id == outlet?.id
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: PanelColors.primary,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    o.name,
                    overflow: TextOverflow.ellipsis,
                    style: o.id == outlet?.id
                        ? const TextStyle(fontWeight: FontWeight.w600)
                        : null,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: PanelColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.storefront_outlined,
              size: 18,
              color: PanelColors.primary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxNameWidth),
                child: Text(
                  outlet?.name ?? 'Немає точок',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more, color: PanelColors.muted),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const decoration = BoxDecoration(
      color: PanelColors.card,
      border: Border(bottom: BorderSide(color: PanelColors.border)),
    );
    if (phone) {
      return Container(
        decoration: decoration,
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 10),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Розділи',
                    onPressed: onMenu,
                    icon: const Icon(Icons.menu),
                  ),
                  const SizedBox(width: 4),
                  Expanded(child: _title()),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Відкрити касу',
                    onPressed: onOpenTill,
                    style: IconButton.styleFrom(
                      backgroundColor: PanelColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.point_of_sale),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Row(
                  children: [
                    Flexible(child: _outletPicker(maxNameWidth: 160)),
                    const SizedBox(width: 8),
                    Flexible(child: _ShiftBadge(shift)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Container(
      height: 60,
      padding: EdgeInsets.symmetric(horizontal: sectionPaddingOf(context).left),
      decoration: decoration,
      child: Row(
        children: [
          Flexible(child: _title()),
          const SizedBox(width: 12),
          _ShiftBadge(shift),
          const Spacer(),
          _outletPicker(maxNameWidth: 220),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: onOpenTill,
            icon: const Icon(Icons.point_of_sale, size: 18),
            label: Text(
              MediaQuery.sizeOf(context).width < 1100
                  ? 'Каса'
                  : 'Відкрити касу',
            ),
          ),
        ],
      ),
    );
  }
}

/// The picked outlet's shift in one badge: open since when, or closed. The
/// details (who opened it) sit in the tooltip.
class _ShiftBadge extends StatelessWidget {
  const _ShiftBadge(this.shift);

  final Future<CurrentShift?>? shift;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CurrentShift?>(
      future: shift,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        if (snapshot.hasError) {
          return const Tooltip(
            message: 'Не вдалося дізнатися стан зміни',
            child: Pill('зміна: ?', color: PanelColors.muted),
          );
        }
        final open = snapshot.data;
        if (open == null) {
          return const Tooltip(
            message: 'Касир відкриває зміну на касі перед першим продажем',
            child: Pill('зміна закрита', color: PanelColors.muted),
          );
        }
        return Tooltip(
          message:
              'Зміна №${open.id}, відкрита '
              '${DateFormat('dd.MM.yyyy HH:mm').format(open.openedAt)}',
          child: Pill(
            '● зміна з ${DateFormat('HH:mm').format(open.openedAt)}',
            color: PanelColors.success,
          ),
        );
      },
    );
  }
}
