import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/features/seller/presentation/bloc/orders/orders_bloc.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';
import 'package:prro/features/seller/presentation/widgets/check/dashed_divider.dart';
import 'package:prro/features/seller/presentation/widgets/seller_list_item.dart';

/// The check's lines, separated by the receipt perforation.
class CheckBody extends StatelessWidget {
  const CheckBody({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrdersBloc, OrdersState>(
      builder: (context, state) {
        final products = switch (state) {
          final OrdersUpdated s => s.products,
          final OrdersError s => s.products,
          final OrdersLoading s => s.products,
          _ => const <Product>[],
        };
        if (products.isEmpty) {
          return const _EmptyOrder();
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: products.length,
          itemBuilder: (context, index) {
            final product = products[index];
            return ListItem(
              quantity: product.quantity,
              name: product.name,
              lineId: product.lineId,
              price: product.effectiveUnitPrice,
              imageUrl: product.imageUrl,
              unit: product.unit,
              selectedOptions: product.selectedOptions,
              selectedBean: product.selectedBean,
            );
          },
          separatorBuilder: (_, _) => const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: DashedDivider(),
          ),
        );
      },
    );
  }
}

class _EmptyOrder extends StatelessWidget {
  const _EmptyOrder();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 40,
              color: TillColors.inkMuted,
            ),
            SizedBox(height: 12),
            Text(
              'Чек порожній',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: TillColors.ink,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Натисніть товар, щоб додати його в чек.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: TillColors.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}
