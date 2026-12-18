import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/di/di.dart';
import 'package:prro/core/domain/order_history.dart';
import 'package:prro/core/domain/repositories/order_history_repository_i.dart';
import 'package:prro/core/presentation/order_history/order_detail_cubit.dart';
import 'package:prro/core/presentation/order_history/order_detail_view.dart';
import 'package:prro/core/presentation/order_history/orders_history_cubit.dart';
import 'package:prro/core/presentation/order_history/shifts_history_cubit.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';
import 'package:prro/features/seller/presentation/widgets/order_history/history_pane.dart';
import 'package:prro/features/seller/presentation/widgets/order_history/orders_pane.dart';
import 'package:prro/features/seller/presentation/widgets/order_history/shifts_pane.dart';

/// Below this width the three panes do not fit side by side and the journal
/// shows one at a time.
const double _kThreePaneWidth = 900;

/// The cashier's sales journal: shifts → the shift's receipts → one receipt,
/// side by side on a tablet and one at a time on a phone, where the system
/// back button steps up a level instead of leaving the screen.
@RoutePage(name: 'SellerOrderHistoryRoute')
class OrderHistoryScreen extends StatelessWidget {
  const OrderHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // A pushed route sits outside SellerScreen's Theme, so the journal
    // applies the till theme itself.
    return Theme(
      data: buildTillTheme(Theme.of(context)),
      child: BlocProvider(
        create: (_) {
          final cubit = ShiftsHistoryCubit(getIt<OrderHistoryRepositoryI>());
          unawaited(cubit.loadFirst());
          return cubit;
        },
        child: const _Journal(),
      ),
    );
  }
}

class _Journal extends StatefulWidget {
  const _Journal();

  @override
  State<_Journal> createState() => _JournalState();
}

class _JournalState extends State<_Journal> {
  final OrderHistoryRepositoryI _repo = getIt<OrderHistoryRepositoryI>();
  ShiftSummary? _shift;
  int? _orderId;
  bool _wide = true;

  void _pickShift(ShiftSummary shift) => setState(() {
    _shift = shift;
    _orderId = null;
  });

  void _pickOrder(int orderId) => setState(() => _orderId = orderId);

  void _back() => setState(() {
    if (_orderId != null) {
      _orderId = null;
    } else {
      _shift = null;
    }
  });

  @override
  Widget build(BuildContext context) {
    final atRoot = _wide || (_shift == null && _orderId == null);
    return BlocListener<ShiftsHistoryCubit, ShiftsHistoryState>(
      listenWhen: (previous, next) =>
          previous is! ShiftsHistoryLoaded && next is ShiftsHistoryLoaded,
      listener: (context, state) {
        // On a tablet the newest shift, usually the open one, is what the
        // cashier came for, so its receipts are shown straight away.
        if (_wide &&
            _shift == null &&
            state is ShiftsHistoryLoaded &&
            state.items.isNotEmpty) {
          _pickShift(state.items.first);
        }
      },
      child: PopScope(
        canPop: atRoot,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: Scaffold(
          appBar: AppBar(title: const Text('Історія замовлень')),
          body: LayoutBuilder(
            builder: (context, constraints) {
              _wide = constraints.maxWidth >= _kThreePaneWidth;
              return Padding(
                padding: const EdgeInsets.all(12),
                child: _wide ? _threePanes() : _onePane(),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _threePanes() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 4, child: _shiftsPane()),
        const SizedBox(width: 12),
        Expanded(flex: 4, child: _ordersPane()),
        const SizedBox(width: 12),
        Expanded(flex: 5, child: _receiptPane()),
      ],
    );
  }

  Widget _onePane() {
    if (_orderId != null) return _receiptPane();
    if (_shift != null) return _ordersPane();
    return _shiftsPane();
  }

  Widget _shiftsPane() =>
      ShiftsPane(selectedId: _shift?.id, onPick: _pickShift);

  Widget _ordersPane() {
    final shift = _shift;
    if (shift == null) {
      return const HistoryPane(
        title: 'Чеки',
        child: HistoryEmpty(
          icon: Icons.arrow_back,
          text: 'Оберіть зміну ліворуч',
        ),
      );
    }
    return BlocProvider(
      key: ValueKey(shift.id),
      create: (_) {
        final cubit = OrdersHistoryCubit(_repo, shift.id);
        unawaited(cubit.loadFirst());
        return cubit;
      },
      child: OrdersPane(
        shift: shift,
        selectedId: _orderId,
        onPick: _pickOrder,
        onBack: _wide ? null : _back,
      ),
    );
  }

  Widget _receiptPane() {
    final orderId = _orderId;
    if (orderId == null) {
      return const HistoryPane(
        title: 'Чек',
        child: HistoryEmpty(
          icon: Icons.receipt_long_outlined,
          text: 'Оберіть чек, щоб побачити його вміст',
        ),
      );
    }
    return HistoryPane(
      title: 'Чек №$orderId',
      onBack: _wide ? null : _back,
      child: BlocProvider(
        key: ValueKey(orderId),
        create: (_) {
          final cubit = OrderDetailCubit(_repo);
          unawaited(cubit.load(orderId));
          return cubit;
        },
        child: OrderDetailView(orderId: orderId),
      ),
    );
  }
}
