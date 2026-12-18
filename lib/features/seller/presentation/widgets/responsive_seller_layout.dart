import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/theme/breakpoints.dart';
import 'package:prro/features/seller/presentation/bloc/orders/orders_bloc.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';
import 'package:prro/features/seller/presentation/widgets/check/check_column.dart';
import 'package:prro/features/seller/presentation/widgets/check/check_pay_button.dart';
import 'package:prro/features/seller/presentation/widgets/items_tiles.dart';

/// Wide: the receipt on the left, the catalog filling the rest.
/// Narrow (phone): «Каталог» and «Чек» as tabs, so each gets the full height,
/// with the pay button pinned under both.
class ResponsiveSellerLayout extends StatelessWidget {
  const ResponsiveSellerLayout({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < kNarrowWidth) {
          return const _PhoneLayout();
        }
        final checkWidth = (constraints.maxWidth * 0.32).clamp(320.0, 400.0);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CheckColumn(width: checkWidth),
            const Expanded(child: ItemsTiles()),
          ],
        );
      },
    );
  }
}

class _PhoneLayout extends StatefulWidget {
  const _PhoneLayout();

  @override
  State<_PhoneLayout> createState() => _PhoneLayoutState();
}

class _PhoneLayoutState extends State<_PhoneLayout> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final lines = context.select<OrdersBloc, int>(
      (bloc) => switch (bloc.state) {
        final OrdersUpdated s => s.products.length,
        final OrdersError s => s.products.length,
        final OrdersLoading s => s.products.length,
        _ => 0,
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              const ButtonSegment(
                value: 0,
                icon: Icon(Icons.grid_view_outlined),
                label: Text('Каталог'),
              ),
              ButtonSegment(
                value: 1,
                icon: const Icon(Icons.receipt_long_outlined),
                label: Text(lines == 0 ? 'Чек' : 'Чек · $lines'),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _tab,
            children: const [
              ItemsTiles(),
              Padding(
                padding: EdgeInsets.only(top: 10),
                child: CheckColumn(showPayButton: false),
              ),
            ],
          ),
        ),
        const ColoredBox(
          color: TillColors.paper,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CheckPayButton(showCount: true),
            ),
          ),
        ),
      ],
    );
  }
}
