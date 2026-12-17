import 'package:injectable/injectable.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/domain/order_history.dart';
import 'package:prro/core/domain/repositories/order_history_repository_i.dart';

@Environment('mock')
@Singleton(as: OrderHistoryRepositoryI)
class OrderHistoryRepositoryMock implements OrderHistoryRepositoryI {
  OrderHistoryRepositoryMock();

  /// One shift a day; the last one opened this morning and is still open, so
  /// the admin overview has sales for today, the week and the month.
  static const int _shiftsCount = 10;
  static const int _ordersPerShift = 33;
  static const int _pageSize = 10;

  /// The drinks of the mock catalog (`AdminPanelApiMock`), price in UAH.
  static const _menu = [
    ('Еспресо', 45),
    ('Американо', 50),
    ('Лате купаж', 65),
    ('Раф лаванда', 95),
    ('Чай чорний', 45),
    ('Матча лате', 90),
    ('Круасан', 55),
    ('Чізкейк', 85),
  ];

  final List<ShiftSummary> _shifts = [];
  final Map<int, List<OrderListItem>> _orders = {};
  final Map<int, OrderDetail> _orderDetails = {};

  List<ShiftSummary> _getShifts() {
    if (_shifts.isNotEmpty) return _shifts;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 8);
    for (var i = 0; i < _shiftsCount; i++) {
      final open = i == _shiftsCount - 1;
      var opened = today.subtract(Duration(days: _shiftsCount - 1 - i));
      if (open && opened.isAfter(now)) {
        opened = now.subtract(const Duration(hours: 1));
      }
      _shifts.add(
        ShiftSummary(
          id: 1000 + i,
          outletId: 1,
          openedBy: 1,
          openedAt: opened,
          closedBy: open ? null : 1,
          closedAt: open ? null : opened.add(const Duration(hours: 13)),
          cashEnd: open ? null : '${1800 + i * 120}.00',
          status: open ? 'open' : 'closed',
        ),
      );
    }
    return _shifts;
  }

  List<OrderListItem> _getOrders(int shiftId) {
    final cached = _orders[shiftId];
    if (cached != null) return cached;
    final shift = _shiftOf(shiftId);
    final list = <OrderListItem>[];
    for (var i = 0; i < _ordersPerShift; i++) {
      final detail = _buildDetail(shift, i);
      // The open shift only has the receipts rung up so far.
      if (detail.createdAt.isAfter(DateTime.now())) break;
      list.add(
        OrderListItem(
          orderId: detail.orderId,
          createdAt: detail.createdAt,
          totalKopecks: detail.totalKopecks,
        ),
      );
    }
    _orders[shiftId] = list;
    return list;
  }

  ShiftSummary _shiftOf(int shiftId) => _getShifts().firstWhere(
    (s) => s.id == shiftId,
    orElse: () => _getShifts().first,
  );

  static Page<T> _paginate<T>(List<T> all, int page) {
    final total = all.length;
    final start = ((page - 1) * _pageSize).clamp(0, total);
    final end = (start + _pageSize).clamp(0, total);
    final items = all.sublist(start, end);
    final hasNext = end < total;
    return Page<T>(
      items: items,
      page: page,
      hasNext: hasNext,
      nextPage: hasNext ? page + 1 : null,
    );
  }

  @override
  Future<Page<ShiftSummary>> getShifts({
    int page = 1,
    String sort = 'opened_at',
    String order = 'desc',
    int? outletId,
  }) async {
    final all = List<ShiftSummary>.from(_getShifts())
      ..sort((a, b) {
        final cmp = switch (sort) {
          'id' => a.id.compareTo(b.id),
          _ => a.openedAt.compareTo(b.openedAt),
        };
        return order == 'asc' ? cmp : -cmp;
      });
    return _paginate(all, page);
  }

  @override
  Future<Page<OrderListItem>> getShiftOrders(
    int shiftId, {
    required String sort,
    required String order,
    int page = 1,
  }) async {
    final all = List<OrderListItem>.from(_getOrders(shiftId))
      ..sort((a, b) {
        final cmp = switch (sort) {
          'total_price' => a.totalKopecks.compareTo(b.totalKopecks),
          _ => a.createdAt.compareTo(b.createdAt),
        };
        return order == 'asc' ? cmp : -cmp;
      });
    return _paginate(all, page);
  }

  @override
  Future<OrderDetail> getOrder(int orderId) async {
    final cached = _orderDetails[orderId];
    if (cached != null) return cached;
    return _buildDetail(_shiftOf(orderId ~/ 1000), orderId % 1000);
  }

  /// Receipt [idx] of [shift], derived from the two numbers alone, so the
  /// list total and the receipt lines always agree.
  OrderDetail _buildDetail(ShiftSummary shift, int idx) {
    final created = shift.openedAt.add(Duration(minutes: 15 * idx + 3));
    final itemCount = (idx % 3) + 1;
    final items = <OrderDetailItem>[];
    var total = 0;
    for (var j = 0; j < itemCount; j++) {
      final (name, uah) = _menu[(idx * 5 + j * 3 + shift.id) % _menu.length];
      final qty = j == 1 && idx.isEven ? 2 : 1;
      // Every fourth first line has oat milk, a 25 UAH surcharge.
      final withMilk = j == 0 && idx % 4 == 0;
      final price = (uah + (withMilk ? 25 : 0)) * 100;
      total += price * qty;
      items.add(
        OrderDetailItem(
          name: name,
          quantity: '$qty',
          unitPriceKopecks: price,
          lineTotalKopecks: price * qty,
          variantId: 'v$j',
          options: withMilk
              ? const [
                  OrderDetailOption(
                    name: 'Вівсяне',
                    priceDeltaKopecks: 2500,
                    quantity: 1,
                  ),
                ]
              : const [],
        ),
      );
    }
    final orderId = shift.id * 1000 + idx;
    final method = idx.isEven ? PaymentMethod.cash : PaymentMethod.terminal;
    final tendered = method == PaymentMethod.cash ? total + 1000 : total;
    return OrderDetail(
      orderId: orderId,
      shiftId: shift.id,
      status: 'completed',
      createdAt: created,
      totalKopecks: total,
      items: items,
      payment: OrderDetailPayment(
        method: method,
        tenderedKopecks: tendered,
        changeKopecks: tendered - total,
        totalKopecks: total,
      ),
    );
  }

  void addMockOrder(OrderReceipt receipt) {
    final shifts = _getShifts();
    if (shifts.isEmpty) return;
    final activeShift = shifts.last;
    final shiftId = activeShift.id;

    final orderId = int.tryParse(receipt.orderId) ?? 9999;

    final listItem = OrderListItem(
      orderId: orderId,
      createdAt: receipt.issuedAt,
      totalKopecks: receipt.totalKopecks,
    );

    _getOrders(shiftId).add(listItem);

    final detail = OrderDetail(
      orderId: orderId,
      shiftId: shiftId,
      // The receipt's own status, not a blanket 'paid': a terminal order is
      // created `pending` and only `completed` once confirmed, and the resume
      // flow (FinishPendingOrderUseCase) branches on exactly this. Reporting
      // 'paid' here would make an unconfirmed card order look settled.
      status: receipt.status.isEmpty ? 'pending' : receipt.status,
      createdAt: receipt.issuedAt,
      totalKopecks: receipt.totalKopecks,
      items: receipt.lines.map((l) {
        return OrderDetailItem(
          name: l.name,
          quantity: l.quantity,
          unitPriceKopecks: l.unitPriceKopecks,
          lineTotalKopecks: l.subtotalKopecks,
          variantId: l.productId,
        );
      }).toList(),
      payment: OrderDetailPayment(
        method: receipt.method,
        tenderedKopecks: receipt.tenderedKopecks,
        changeKopecks: receipt.changeKopecks,
        totalKopecks: receipt.totalKopecks,
      ),
    );

    _orderDetails[orderId] = detail;
  }
}
