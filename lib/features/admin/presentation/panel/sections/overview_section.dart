import 'package:decimal/decimal.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/domain/order_history.dart';
import 'package:prro/core/domain/repositories/order_history_repository_i.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

enum _Period {
  today('Сьогодні'),
  week('7 днів'),
  month('30 днів');

  const _Period(this.label);

  final String label;

  DateTime since(DateTime now) {
    final midnight = DateTime(now.year, now.month, now.day);
    return switch (this) {
      _Period.today => midnight,
      _Period.week => midnight.subtract(const Duration(days: 6)),
      _Period.month => midnight.subtract(const Duration(days: 29)),
    };
  }
}

/// The backend has no sales report yet, so the panel adds the numbers up from
/// the shift history. These caps keep that to a bounded number of requests:
/// a busy month is thousands of receipts. A report endpoint that aggregates in
/// SQL would make both caps unnecessary.
const _maxListPages = 50; // 20 receipts per page → up to 1 000 receipts
const _maxDetails = 150; // receipts opened for the top-products table
const _detailBatch = 10;

class _TopProduct {
  _TopProduct(this.name);

  final String name;
  Decimal quantity = Decimal.zero;
  int revenueKopecks = 0;
}

class _Sales {
  const _Sales({
    required this.receipts,
    required this.revenueKopecks,
    required this.truncated,
    required this.top,
    required this.topFrom,
  });

  final int receipts;
  final int revenueKopecks;

  /// The receipt cap was hit, so the numbers are a lower bound.
  final bool truncated;
  final List<_TopProduct> top;

  /// How many of the period's receipts the top-products table is built from.
  final int topFrom;

  int get averageKopecks => receipts == 0 ? 0 : revenueKopecks ~/ receipts;
}

Future<_Sales> _loadSales(
  OrderHistoryRepositoryI repo,
  int outletId,
  DateTime since,
) async {
  final orders = <OrderListItem>[];
  var pages = 0;
  var truncated = false;
  int? shiftPage = 1;
  // Shifts come newest first. A shift closed before the period starts ends
  // the walk: every older one closed earlier still.
  outer:
  while (shiftPage != null) {
    final shifts = await repo.getShifts(page: shiftPage, outletId: outletId);
    for (final shift in shifts.items) {
      final closedAt = shift.closedAt;
      if (closedAt != null && closedAt.isBefore(since)) break outer;
      int? page = 1;
      while (page != null) {
        if (pages == _maxListPages) {
          truncated = true;
          break outer;
        }
        final result = await repo.getShiftOrders(
          shift.id,
          sort: 'created_at',
          order: 'desc',
          page: page,
        );
        pages++;
        final inPeriod = result.items.takeWhile(
          (o) => !o.createdAt.isBefore(since),
        );
        orders.addAll(inPeriod);
        final reachedOlder = inPeriod.length < result.items.length;
        page = result.hasNext && !reachedOlder
            ? (result.nextPage ?? page + 1)
            : null;
      }
    }
    shiftPage = shifts.hasNext ? (shifts.nextPage ?? shiftPage + 1) : null;
  }

  // Top products need the receipt lines, one request per receipt, so only the
  // most recent receipts are opened, a batch at a time.
  final byName = <String, _TopProduct>{};
  final sample = orders.take(_maxDetails).toList();
  for (var i = 0; i < sample.length; i += _detailBatch) {
    final batch = sample.skip(i).take(_detailBatch);
    final details = await Future.wait(
      batch.map((o) => repo.getOrder(o.orderId)),
    );
    for (final detail in details) {
      for (final item in detail.items) {
        byName.putIfAbsent(item.name, () => _TopProduct(item.name))
          ..revenueKopecks += item.lineTotalKopecks
          ..quantity += Decimal.tryParse(item.quantity) ?? Decimal.one;
      }
    }
  }
  final top = byName.values.toList()
    ..sort((a, b) => b.revenueKopecks.compareTo(a.revenueKopecks));

  return _Sales(
    receipts: orders.length,
    revenueKopecks: orders.fold(0, (sum, o) => sum + o.totalKopecks),
    truncated: truncated,
    top: top.take(7).toList(),
    topFrom: sample.length,
  );
}

/// The outlet at a glance: sales for a period, what sells best, and what is
/// running out.
class OverviewSection extends StatefulWidget {
  const OverviewSection({
    required this.outlet,
    required this.onOpenStock,
    super.key,
  });

  final Outlet outlet;
  final VoidCallback onOpenStock;

  @override
  State<OverviewSection> createState() => _OverviewSectionState();
}

class _OverviewSectionState extends State<OverviewSection> {
  _Period _period = _Period.today;
  late Future<_Sales> _sales = _loadSalesFor(_period);
  late Future<(List<Ingredient>, List<Unit>)> _stock = _loadStock();

  Future<_Sales> _loadSalesFor(_Period period) => _loadSales(
    context.read<OrderHistoryRepositoryI>(),
    widget.outlet.id,
    period.since(DateTime.now()),
  );

  Future<(List<Ingredient>, List<Unit>)> _loadStock() {
    final api = context.read<AdminPanelApi>();
    return (api.ingredients(widget.outlet.id), api.units()).wait;
  }

  void _reload() => setState(() {
    _sales = _loadSalesFor(_period);
    _stock = _loadStock();
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < kSplitWidth;
        final top = _topProducts();
        final low = _lowStock();
        return ListView(
          padding: sectionPadding(constraints.maxWidth),
          children: [
            Row(
              children: [
                SegmentedButton<_Period>(
                  showSelectedIcon: false,
                  segments: [
                    for (final p in _Period.values)
                      ButtonSegment(value: p, label: Text(p.label)),
                  ],
                  selected: {_period},
                  onSelectionChanged: (s) => setState(() {
                    _period = s.first;
                    _sales = _loadSalesFor(_period);
                  }),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Оновити',
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _kpis(),
            const SizedBox(height: 12),
            if (narrow) ...[
              top,
              const SizedBox(height: 12),
              low,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: top),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: low),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _kpis() {
    return FutureBuilder<_Sales>(
      future: _sales,
      builder: (context, snapshot) {
        final sales = snapshot.data;
        final loading = snapshot.connectionState != ConnectionState.done;
        final prefix = sales != null && sales.truncated ? '≥ ' : '';
        String show(String Function(_Sales s) value) => snapshot.hasError
            ? 'н/д'
            : sales == null || loading
            ? '…'
            : value(sales);
        return Row(
          children: [
            Expanded(
              child: _Kpi(
                label: 'Виручка',
                value: show((s) => '$prefix${formatUah(s.revenueKopecks)}'),
                hint: sales != null && sales.truncated
                    ? 'Пораховано перші 1 000 чеків періоду'
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Kpi(
                label: 'Чеки',
                value: show((s) => '$prefix${s.receipts}'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Kpi(
                label: 'Середній чек',
                value: show((s) => formatUah(s.averageKopecks)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _topProducts() {
    return PanelCard(
      child: FutureBuilder<_Sales>(
        future: _sales,
        builder: (context, snapshot) {
          final sales = snapshot.data;
          Widget body;
          if (snapshot.hasError) {
            body = ErrorState(error: snapshot.error!, onRetry: _reload);
          } else if (sales == null ||
              snapshot.connectionState != ConnectionState.done) {
            body = const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
          } else if (sales.top.isEmpty) {
            body = EmptyState(
              icon: Icons.local_cafe_outlined,
              text: 'За ${_period.label.toLowerCase()} продажів немає',
            );
          } else {
            body = PanelTable(
              shrinkWrap: true,
              columns: const [
                PanelColumn('Товар', flex: 4),
                PanelColumn('К-сть', flex: 2, numeric: true),
                PanelColumn('Виручка', flex: 3, numeric: true),
              ],
              rows: [
                for (final p in sales.top)
                  [
                    Text(p.name, overflow: TextOverflow.ellipsis),
                    Text(
                      '${p.quantity}',
                      style: const TextStyle(fontFeatures: kTabular),
                    ),
                    Text(
                      formatUah(p.revenueKopecks),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontFeatures: kTabular,
                      ),
                    ),
                  ],
              ],
            );
          }
          final partial = sales != null && sales.topFrom < sales.receipts;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: 'Топ товарів',
                actions: [
                  if (partial)
                    Tooltip(
                      message:
                          'За останніми ${sales.topFrom} чеками періоду: '
                          'кожен чек вимагає окремого запиту до сервера',
                      child: const Icon(
                        Icons.info_outline,
                        size: 18,
                        color: PanelColors.muted,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              body,
            ],
          );
        },
      ),
    );
  }

  Widget _lowStock() {
    return PanelCard(
      child: FutureBuilder<(List<Ingredient>, List<Unit>)>(
        future: _stock,
        builder: (context, snapshot) {
          Widget body;
          var count = 0;
          if (snapshot.hasError) {
            body = ErrorState(error: snapshot.error!, onRetry: _reload);
          } else if (!snapshot.hasData) {
            body = const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
          } else {
            final (ingredients, units) = snapshot.requireData;
            final names = {for (final u in units) u.id: u.name};
            final low = ingredients.where((i) => i.isLow).toList()
              ..sort((a, b) => a.quantity.compareTo(b.quantity));
            count = low.length;
            body = low.isEmpty
                ? const EmptyState(
                    icon: Icons.check_circle_outline,
                    text: 'Усі залишки вище порога',
                  )
                : PanelTable(
                    shrinkWrap: true,
                    columns: const [
                      PanelColumn('Інгредієнт', flex: 3),
                      PanelColumn('Залишок', flex: 2, numeric: true),
                    ],
                    rows: [
                      for (final i in low)
                        [
                          Text(i.name, overflow: TextOverflow.ellipsis),
                          Text(
                            '${i.quantity} ${names[i.unitId] ?? ''}',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabular,
                              color: i.quantity.sign < 0
                                  ? PanelColors.danger
                                  : PanelColors.warning,
                            ),
                          ),
                        ],
                    ],
                  );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: 'Закінчується',
                count: snapshot.hasData ? count : null,
                actions: [
                  TextButton(
                    onPressed: widget.onOpenStock,
                    child: const Text('Склад'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              body,
            ],
          );
        },
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final card = PanelCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: PanelColors.muted),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: PanelColors.accent,
                fontFeatures: kTabular,
              ),
            ),
          ),
        ],
      ),
    );
    return hint == null ? card : Tooltip(message: hint, child: card);
  }
}
