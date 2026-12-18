import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/domain/order_history.dart';
import 'package:prro/core/presentation/order_history/order_history_error_view.dart';
import 'package:prro/core/presentation/order_history/orders_history_cubit.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/seller/presentation/widgets/order_history/history_pane.dart';

enum _Sort {
  newest('Спочатку нові', 'created_at', 'desc'),
  oldest('Спочатку старі', 'created_at', 'asc'),
  priciest('Дорожчі', 'total_price', 'desc'),
  cheapest('Дешевші', 'total_price', 'asc');

  const _Sort(this.label, this.column, this.order);

  final String label;
  final String column;
  final String order;
}

/// The middle pane: receipts of one shift with a search and a sort.
///
/// Sorting goes to the backend. The search matches the receipt number or the
/// amount among the receipts already loaded, since the API has no text filter.
class OrdersPane extends StatefulWidget {
  const OrdersPane({
    required this.shift,
    required this.selectedId,
    required this.onPick,
    this.onBack,
    super.key,
  });

  final ShiftSummary shift;
  final int? selectedId;
  final ValueChanged<int> onPick;
  final VoidCallback? onBack;

  @override
  State<OrdersPane> createState() => _OrdersPaneState();
}

class _OrdersPaneState extends State<OrdersPane> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  _Sort _sortOf(OrdersHistoryCubit cubit) => _Sort.values.firstWhere(
    (s) => s.column == cubit.sort && s.order == cubit.order,
    orElse: () => _Sort.newest,
  );

  bool _matches(OrderListItem order) {
    final q = _query.trim().replaceAll(',', '.').replaceAll('№', '');
    if (q.isEmpty) return true;
    return order.orderId.toString().contains(q) ||
        formatAmount(order.totalKopecks).contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<OrdersHistoryCubit>();
    final state = cubit.state;
    final sort = _sortOf(cubit);
    return HistoryPane(
      title: 'Чеки зміни №${widget.shift.id}',
      subtitle: state is OrdersHistoryLoaded ? _summary(state) : null,
      onBack: widget.onBack,
      toolbar: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                isDense: true,
                hintText: '№ чека або сума',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Очистити',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<_Sort>(
            tooltip: 'Сортування',
            initialValue: sort,
            onSelected: (s) => cubit.setSorting(s.column, s.order),
            itemBuilder: (_) => [
              for (final s in _Sort.values)
                PopupMenuItem(value: s, child: Text(s.label)),
            ],
            child: _SortButton(label: sort.label),
          ),
        ],
      ),
      child: switch (state) {
        OrdersHistoryInitial() || OrdersHistoryLoading() => const Center(
          child: CircularProgressIndicator(),
        ),
        OrdersHistoryError(:final message) => OrderHistoryErrorView(
          message: message,
          onRetry: cubit.loadFirst,
        ),
        OrdersHistoryLoaded() => _list(cubit, state),
      },
    );
  }

  String _summary(OrdersHistoryLoaded state) {
    final count = state.items.length;
    if (state.hasNext) return 'Показано $count, є ще';
    final total = state.items.fold<int>(0, (sum, o) => sum + o.totalKopecks);
    return '$count ${_receipts(count)} · ${formatUah(total)}';
  }

  Widget _list(OrdersHistoryCubit cubit, OrdersHistoryLoaded state) {
    final orders = state.items.where(_matches).toList();
    if (state.items.isEmpty) {
      return const HistoryEmpty(
        icon: Icons.receipt_long_outlined,
        text: 'У цій зміні ще немає чеків',
      );
    }
    if (orders.isEmpty && !state.hasNext) {
      return const HistoryEmpty(
        icon: Icons.search_off,
        text: 'Нічого не знайдено',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: orders.length + (state.hasNext ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == orders.length) {
          return LoadMoreRow(
            loading: state.isLoadingMore,
            failed: state.loadMoreError,
            onMore: cubit.loadMore,
          );
        }
        final order = orders[index];
        return _OrderTile(
          order: order,
          selected: order.orderId == widget.selectedId,
          onTap: () => widget.onPick(order.orderId),
        );
      },
    );
  }
}

String _receipts(int n) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod10 == 1 && mod100 != 11) return 'чек';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return 'чеки';
  return 'чеків';
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.sort, size: 20),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({
    required this.order,
    required this.selected,
    required this.onTap,
  });

  final OrderListItem order;
  final bool selected;
  final VoidCallback onTap;

  static final _time = DateFormat('HH:mm');

  @override
  Widget build(BuildContext context) {
    return HistoryTile(
      title: 'Чек №${order.orderId}',
      subtitle: _time.format(order.createdAt),
      selected: selected,
      onTap: onTap,
      trailing: Text(
        formatUah(order.totalKopecks),
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }
}
