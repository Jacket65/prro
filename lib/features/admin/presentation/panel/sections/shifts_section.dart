import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:prro/core/domain/order_history.dart';
import 'package:prro/core/domain/repositories/order_history_repository_i.dart';
import 'package:prro/core/presentation/order_history/order_detail_cubit.dart';
import 'package:prro/core/presentation/order_history/order_detail_view.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

final _dateTime = DateFormat('dd.MM.yyyy HH:mm');
final _time = DateFormat('HH:mm');

/// The outlet's journal as three columns: shifts → the shift's sales → the
/// receipt. Both lists page through the backend 20 rows at a time.
class ShiftsSection extends StatefulWidget {
  const ShiftsSection({required this.outlet, super.key});

  final Outlet outlet;

  @override
  State<ShiftsSection> createState() => _ShiftsSectionState();
}

class _ShiftsSectionState extends State<ShiftsSection> {
  late final OrderHistoryRepositoryI _repo = context
      .read<OrderHistoryRepositoryI>();
  late final _shifts = _PagedList<ShiftSummary>(
    (page) => _repo.getShifts(page: page, outletId: widget.outlet.id),
  );
  _PagedList<OrderListItem>? _orders;
  ShiftSummary? _shift;
  int? _orderId;

  /// One column at a time (portrait tablet): the deepest pick decides which.
  bool _single = false;

  @override
  void initState() {
    super.initState();
    unawaited(_shifts.loadMore(_refresh));
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _pickShift(ShiftSummary shift) {
    final orders = _PagedList<OrderListItem>(
      (page) => _repo.getShiftOrders(
        shift.id,
        sort: 'created_at',
        order: 'desc',
        page: page,
      ),
    );
    setState(() {
      _shift = shift;
      _orders = orders;
      _orderId = null;
    });
    unawaited(orders.loadMore(_refresh));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _single = constraints.maxWidth < kSplitWidth;
        return Padding(
          padding: sectionPadding(constraints.maxWidth),
          child: _single
              ? (_orderId != null
                    ? _receiptPane()
                    : _shift != null
                    ? _ordersPane()
                    : _shiftsPane())
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 4, child: _shiftsPane()),
                    const SizedBox(width: 16),
                    Expanded(flex: 3, child: _ordersPane()),
                    const SizedBox(width: 16),
                    Expanded(flex: 4, child: _receiptPane()),
                  ],
                ),
        );
      },
    );
  }

  Widget _shiftsPane() {
    return PanelCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Зміни',
            actions: [
              IconButton(
                tooltip: 'Оновити',
                onPressed: () {
                  _shifts.reset();
                  unawaited(_shifts.loadMore(_refresh));
                  _refresh();
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _shifts.build(
              empty: 'Змін ще не було',
              onMore: () => _shifts.loadMore(_refresh),
              item: (shift) {
                final closedAt = shift.closedAt;
                final open = closedAt == null;
                final opened = _dateTime.format(shift.openedAt);
                final cash = shift.cashEnd == null
                    ? ''
                    : ' · в касі ${shift.cashEnd} ₴';
                return PaneTile(
                  title: 'Зміна №${shift.id}',
                  subtitle: open
                      ? 'з $opened'
                      : '$opened – ${_time.format(closedAt)}$cash',
                  leading: Icon(
                    open ? Icons.lock_open_rounded : Icons.lock_outline,
                    color: open ? PanelColors.success : PanelColors.muted,
                  ),
                  trailing: open
                      ? const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Pill('відкрита', color: PanelColors.success),
                        )
                      : null,
                  selected: shift.id == _shift?.id,
                  onTap: () => _pickShift(shift),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _ordersPane() {
    final orders = _orders;
    return PanelCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: _shift == null ? 'Чеки' : 'Чеки зміни №${_shift!.id}',
            onBack: _single ? () => setState(() => _shift = null) : null,
            actions: const [
              Tooltip(
                message: 'Лише завершені чеки',
                child: Icon(
                  Icons.info_outline,
                  size: 18,
                  color: PanelColors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: orders == null
                ? const EmptyState(
                    icon: Icons.arrow_back,
                    text: 'Оберіть зміну ліворуч',
                  )
                : orders.build(
                    empty: 'За цю зміну продажів немає',
                    onMore: () => orders.loadMore(_refresh),
                    item: (order) => PaneTile(
                      title: 'Чек №${order.orderId}',
                      subtitle: _dateTime.format(order.createdAt),
                      trailing: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          formatUah(order.totalKopecks),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: PanelColors.primary,
                          ),
                        ),
                      ),
                      selected: order.orderId == _orderId,
                      onTap: () => setState(() => _orderId = order.orderId),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _receiptPane() {
    final orderId = _orderId;
    if (orderId == null) {
      return const PanelCard(
        child: EmptyState(
          icon: Icons.receipt_long_outlined,
          text: 'Оберіть чек, щоб побачити його вміст',
        ),
      );
    }
    final receipt = BlocProvider(
      key: ValueKey(orderId),
      create: (_) {
        final cubit = OrderDetailCubit(_repo);
        unawaited(cubit.load(orderId));
        return cubit;
      },
      child: OrderDetailView(orderId: orderId),
    );
    return PanelCard(
      padding: const EdgeInsets.all(8),
      child: _single
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: SectionHeader(
                    title: 'Чек №$orderId',
                    onBack: () => setState(() => _orderId = null),
                  ),
                ),
                Expanded(child: receipt),
              ],
            )
          : receipt,
    );
  }
}

/// A list the backend pages through: the loaded rows plus where to continue.
class _PagedList<T> {
  _PagedList(this._fetch);

  final Future<Page<T>> Function(int page) _fetch;
  final List<T> items = [];
  int? _next = 1;
  bool _loading = false;
  Object? _error;

  void reset() {
    items.clear();
    _next = 1;
    _error = null;
  }

  Future<void> loadMore(VoidCallback onUpdate) async {
    final page = _next;
    if (page == null || _loading) return;
    _loading = true;
    _error = null;
    onUpdate();
    try {
      final result = await _fetch(page);
      items.addAll(result.items);
      _next = result.hasNext ? (result.nextPage ?? page + 1) : null;
    } on Object catch (e) {
      _error = e;
    } finally {
      _loading = false;
      onUpdate();
    }
  }

  Widget build({
    required String empty,
    required Widget Function(T item) item,
    required VoidCallback onMore,
  }) {
    if (items.isEmpty) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      if (_error != null) return ErrorState(error: _error!, onRetry: onMore);
      return EmptyState(icon: Icons.inbox_outlined, text: empty);
    }
    return ListView(
      children: [
        for (final row in items) item(row),
        if (_next != null || _error != null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : OutlinedButton(
                    onPressed: onMore,
                    child: Text(
                      _error != null ? 'Спробувати ще раз' : 'Показати ще',
                    ),
                  ),
          ),
      ],
    );
  }
}
