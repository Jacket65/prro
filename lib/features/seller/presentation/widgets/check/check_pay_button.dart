import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/seller/presentation/bloc/balance/balance_cubit.dart';
import 'package:prro/features/seller/presentation/bloc/orders/orders_bloc.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';
import 'package:prro/features/seller/presentation/widgets/check/payment_dialog/payment_dialog.dart';

/// The payment modal itself now lives in `payment_dialog/` (one file per
/// view); it stays importable from here so this file's public surface is
/// unchanged.
export 'package:prro/features/seller/presentation/widgets/check/payment_dialog/payment_dialog.dart';

/// The pay button: the one place the till uses the money colour
/// ([TillColors.pay]). Tapping it opens the payment modal, which receives the
/// current total; the two blocs it drives (orders and balance) travel with it.
///
/// [showCount] adds the number of lines, for the phone where the check sits
/// on another tab.
class CheckPayButton extends StatelessWidget {
  const CheckPayButton({super.key, this.showCount = false});

  final bool showCount;

  @override
  Widget build(BuildContext sellerContext) {
    return BlocBuilder<OrdersBloc, OrdersState>(
      builder: (context, state) {
        final (totalKopecks, lines) = switch (state) {
          final OrdersUpdated s => (
            kopecksFromDecimal(s.total),
            s.products.length,
          ),
          final OrdersError s => (
            kopecksFromDecimal(s.total),
            s.products.length,
          ),
          _ => (0, 0),
        };
        final enabled = totalKopecks > 0;
        final count = showCount && lines > 0 ? ' · $lines поз.' : '';

        return FilledButton(
          onPressed: enabled
              ? () => _openPaymentDialog(sellerContext, totalKopecks)
              : null,
          style: payButtonStyle(height: 64, fontSize: 22),
          child: Text(
            enabled ? 'Оплата ${formatUah(totalKopecks)}$count' : 'Оплата',
          ),
        );
      },
    );
  }

  Future<void> _openPaymentDialog(
    BuildContext sellerContext,
    int totalKopecks,
  ) {
    return showDialog(
      context: sellerContext,
      barrierDismissible: false,
      builder: (dialogContext) {
        return MultiBlocProvider(
          providers: [
            BlocProvider.value(value: sellerContext.read<OrdersBloc>()),
            BlocProvider.value(value: sellerContext.read<BalanceCubit>()),
          ],
          child: PaymentDialog(totalKopecks: totalKopecks),
        );
      },
    );
  }
}
