import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/theme/breakpoints.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:prro/features/auth/presentation/bloc/auth_state.dart';
import 'package:prro/features/seller/presentation/bloc/balance/balance_cubit.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';
import 'package:prro/features/seller/presentation/widgets/search_field.dart';

/// The till's espresso band: brand, cash in the drawer, and the actions.
///
/// Wide: «Coffee Beans · Каса», the drawer balance, search, the admin
/// switch, the shift menu, the cashier's name and «Вийти». Narrow (phone):
/// the balance and icon buttons only, each with a tooltip as its name.
class ResponsiveSellerAppBar extends StatefulWidget
    implements PreferredSizeWidget {
  const ResponsiveSellerAppBar({
    required this.onLogout,
    required this.onCloseShift,
    required this.theme,
    this.shiftMenuBuilder,
    this.onOpenAdmin,
    super.key,
  });

  final VoidCallback onLogout;
  final VoidCallback onCloseShift;

  /// Switches to the admin panel; `null` hides the button (a cashier has no
  /// panel to go to).
  final VoidCallback? onOpenAdmin;
  final ThemeData theme;
  final Widget Function(BuildContext context, {required bool isNarrow})?
  shiftMenuBuilder;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  State<ResponsiveSellerAppBar> createState() => _ResponsiveSellerAppBarState();
}

class _ResponsiveSellerAppBarState extends State<ResponsiveSellerAppBar> {
  bool _isSearching = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < kNarrowWidth;
        return AppBar(
          backgroundColor: TillColors.bar,
          foregroundColor: Colors.white,
          toolbarHeight: 64,
          automaticallyImplyLeading: false,
          titleSpacing: 12,
          title: _isSearching
              ? Row(
                  children: [
                    IconButton(
                      onPressed: _exitSearch,
                      tooltip: 'Закрити пошук',
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(child: SearchField(autofocus: true)),
                  ],
                )
              : _title(context, isNarrow: isNarrow),
        );
      },
    );
  }

  Widget _title(BuildContext context, {required bool isNarrow}) {
    return Row(
      children: [
        if (!isNarrow) ...[const _Wordmark(), const SizedBox(width: 20)],
        // Expanded, not Flexible + Spacer: those would split the free room
        // in half and cut the balance short on a phone.
        const Expanded(
          child: Align(alignment: Alignment.centerLeft, child: _BalancePill()),
        ),
        IconButton(
          onPressed: _enterSearch,
          icon: const Icon(Icons.search, color: Colors.white),
          tooltip: 'Пошук товару',
        ),
        if (widget.onOpenAdmin != null)
          if (isNarrow)
            IconButton(
              onPressed: widget.onOpenAdmin,
              tooltip: 'Адмінка',
              icon: const Icon(
                Icons.space_dashboard_outlined,
                color: Colors.white,
              ),
            )
          else
            TextButton.icon(
              onPressed: widget.onOpenAdmin,
              style: _onBar,
              icon: const Icon(Icons.space_dashboard_outlined, size: 20),
              label: const Text('Адмінка'),
            ),
        if (widget.shiftMenuBuilder != null)
          widget.shiftMenuBuilder!(context, isNarrow: isNarrow),
        if (!isNarrow) ...[
          const SizedBox(width: 8),
          const _CashierName(),
          const SizedBox(width: 4),
        ],
        if (isNarrow)
          IconButton(
            onPressed: widget.onLogout,
            tooltip: 'Вийти',
            icon: const Icon(Icons.logout, color: Colors.white),
          )
        else
          TextButton.icon(
            onPressed: widget.onLogout,
            style: _onBar,
            icon: const Icon(Icons.logout, size: 20),
            label: const Text('Вийти'),
          ),
      ],
    );
  }

  static final ButtonStyle _onBar = TextButton.styleFrom(
    foregroundColor: Colors.white,
    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
  );

  void _enterSearch() {
    if (!_isSearching) setState(() => _isSearching = true);
  }

  void _exitSearch() {
    if (_isSearching) setState(() => _isSearching = false);
  }
}

/// No logo yet (see DESIGN.md): the name stands as text.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return const Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Coffee Beans',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(
            text: '  Каса',
            style: TextStyle(
              color: TillColors.onBarMuted,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      maxLines: 1,
    );
  }
}

/// Cash in the drawer, always visible: the cashier checks it before change.
class _BalancePill extends StatelessWidget {
  const _BalancePill();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BalanceCubit, BalanceState>(
      builder: (context, state) {
        final (label, value) = switch (state) {
          BalanceLoaded(:final balance) => ('В касі', formatUah(balance)),
          BalanceError() => ('Баланс', 'недоступний'),
          _ => ('В касі', '…'),
        };
        return Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: TillColors.onBarMuted),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Tooltip(
            message: state is BalanceError
                ? state.message
                : 'Готівка в касі на цю зміну',
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$label ',
                    style: const TextStyle(
                      color: TillColors.onBarMuted,
                      fontSize: 14,
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      },
    );
  }
}

class _CashierName extends StatelessWidget {
  const _CashierName();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (_, state) {
        final name = switch (state) {
          AuthAuthenticated(:final user) => user.username,
          _ => '',
        };
        if (name.isEmpty) return const SizedBox.shrink();
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: TillColors.onBarMuted, fontSize: 15),
          ),
        );
      },
    );
  }
}
