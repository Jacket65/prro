import 'package:decimal/decimal.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/domain/bean.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/domain/drink_option.dart';
import 'package:prro/core/domain/measure_unit.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/seller/presentation/bloc/orders/orders_bloc.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';
import 'package:prro/features/seller/presentation/widgets/options_picker_dialog.dart';

class ListItem extends StatefulWidget {
  const ListItem({
    required this.lineId,
    required this.name,
    required this.price,
    required this.imageUrl,
    required this.quantity,
    super.key,
    this.unit,
    this.selectedOptions = const [],
    this.selectedBean,
  });
  final String lineId;
  final String name;
  final Decimal price;
  final String imageUrl;
  final Decimal quantity;
  final MeasureUnit? unit;
  final List<SelectedOption> selectedOptions;
  final Bean? selectedBean;

  @override
  State<ListItem> createState() => _ListItemState();
}

class _ListItemState extends State<ListItem> {
  /// Whether the line carries any customisation (drives the tap hint).
  bool get _hasChoices =>
      widget.selectedOptions.isNotEmpty || widget.selectedBean != null;

  /// Short summary of picked options and bean, e.g. "Соєве · Сироп ×2 · Арабіка
  /// Колумбія".
  String get _choicesSummary {
    final parts = widget.selectedOptions
        .map((o) => o.quantity > 1 ? '${o.name} ×${o.quantity}' : o.name)
        .toList();
    if (widget.selectedBean != null) parts.add(widget.selectedBean!.name);
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext sellerContext) {
    return BlocBuilder<OrdersBloc, OrdersState>(
      builder: (context, state) {
        final products = switch (state) {
          final OrdersUpdated s => s.products,
          final OrdersError s => s.products,
          final OrdersLoading s => s.products,
          _ => <Product>[],
        };

        // Знаходимо продукт у стані для передачі в івенти
        final productIndex = products.indexWhere(
          (e) => e.lineId == widget.lineId,
        );
        final currentProduct = productIndex != -1
            ? products[productIndex]
            : null;

        void remove() {
          if (currentProduct == null) return;
          context.read<OrdersBloc>().add(RemoveProduct(currentProduct));
        }

        void add() {
          if (currentProduct == null) return;
          context.read<OrdersBloc>().add(AddProduct(currentProduct));
        }

        return Slidable(
          // The key keeps Slidable stable inside the ListView.
          key: ValueKey(widget.lineId),
          // Swipe left reveals «Видалити»; «−» at one unit removes the line
          // too, so the swipe is a shortcut, not the only way.
          endActionPane: ActionPane(
            motion: const ScrollMotion(),
            extentRatio: 0.28,
            children: [
              SlidableAction(
                onPressed: (context) {
                  if (currentProduct != null) {
                    context.read<OrdersBloc>().add(
                      DeleteProductLine(currentProduct),
                    );
                  }
                },
                backgroundColor: TillColors.danger,
                foregroundColor: Colors.white,
                icon: Icons.delete_outline,
                label: 'Видалити',
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _onTap(context, products),
              child: Semantics(
                hint: 'Змінити кількість і опції',
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                  child: Row(
                    children: [
                      Expanded(child: _details()),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Text(
                              formatUah(
                                kopecksFromDecimal(
                                  widget.price * widget.quantity,
                                ),
                              ),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: TillColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _QtyButton(
                                icon: Icons.remove,
                                tooltip: 'Менше: ${widget.name}',
                                onPressed: remove,
                              ),
                              ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 52),
                                child: Text(
                                  formatQuantity(widget.quantity, widget.unit),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: TillColors.ink,
                                  ),
                                ),
                              ),
                              _QtyButton(
                                icon: Icons.add,
                                tooltip: 'Більше: ${widget.name}',
                                onPressed: add,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _details() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.name,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: TillColors.ink,
          ),
        ),
        if (_hasChoices) ...[
          const SizedBox(height: 2),
          Text(
            _choicesSummary,
            style: const TextStyle(fontSize: 13, color: TillColors.inkMuted),
          ),
        ],
        const SizedBox(height: 2),
        Text(
          '${formatUah(kopecksFromDecimal(widget.price))} за '
          '${widget.unit?.name ?? 'шт'}',
          style: const TextStyle(fontSize: 13, color: TillColors.inkMuted),
        ),
      ],
    );
  }

  /// Tapping a cart line lets the cashier change the drink's options/bean.
  /// Opens the line editor (quantity + options).
  Future<void> _onTap(BuildContext context, List<Product> products) async {
    final product = products.firstWhere(
      (p) => p.lineId == widget.lineId,
      // The line always exists in state; this fallback keeps the type checker
      // happy. Recover the variant id from the lineId prefix.
      orElse: () => Product(
        id: widget.lineId.split('#').first,
        name: widget.name,
        price: widget.price,
        imageUrl: widget.imageUrl,
        quantity: widget.quantity,
        unit: widget.unit,
        selectedOptions: widget.selectedOptions,
        selectedBean: widget.selectedBean,
      ),
    );
    await openLineEditor(context, product);
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        foregroundColor: TillColors.ink,
        side: const BorderSide(color: TillColors.inkMuted),
        minimumSize: const Size(44, 44),
        fixedSize: const Size(44, 44),
      ),
    );
  }
}
