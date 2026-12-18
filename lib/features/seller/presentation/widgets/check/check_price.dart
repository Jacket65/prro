import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/seller/presentation/bloc/orders/orders_bloc.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';

/// «Разом» at the foot of the receipt, in the largest figures on the check.
class CheckPrice extends StatelessWidget {
  const CheckPrice({super.key});

  @override
  Widget build(BuildContext context) {
    final totalKopecks = context.select<OrdersBloc, int>((bloc) {
      final state = bloc.state;
      return state is OrdersUpdated ? kopecksFromDecimal(state.total) : 0;
    });

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          const Text(
            'Разом',
            style: TextStyle(fontSize: 18, color: TillColors.inkMuted),
          ),
          const Spacer(),
          Text(
            formatUah(totalKopecks),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: TillColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
