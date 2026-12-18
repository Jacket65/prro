import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/domain/order_history.dart';
import 'package:prro/core/presentation/order_history/order_history_error_view.dart';
import 'package:prro/core/presentation/order_history/shifts_history_cubit.dart';
import 'package:prro/core/theme/theme.dart';
import 'package:prro/features/seller/presentation/widgets/order_history/history_pane.dart';

enum _Period {
  all('Усі', null),
  today('Сьогодні', 0),
  week('7 днів', 6),
  month('30 днів', 29);

  const _Period(this.label, this.daysBack);

  final String label;

  /// Days before today the period starts; null means no limit.
  final int? daysBack;

  DateTime? since(DateTime now) {
    final days = daysBack;
    if (days == null) return null;
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: days));
  }
}

/// The left pane: the outlet's shifts, newest first, with a period filter.
///
/// The backend has no date filter for shifts, so the period is applied to the
/// pages already loaded. Shifts arrive sorted by opening time, so once the last
/// loaded shift is older than the period start, no further page can match and
/// «Показати ще» is hidden.
class ShiftsPane extends StatefulWidget {
  const ShiftsPane({required this.selectedId, required this.onPick, super.key});

  final int? selectedId;
  final ValueChanged<ShiftSummary> onPick;

  @override
  State<ShiftsPane> createState() => _ShiftsPaneState();
}

class _ShiftsPaneState extends State<ShiftsPane> {
  _Period _period = _Period.all;

  @override
  Widget build(BuildContext context) {
    return HistoryPane(
      title: 'Зміни',
      toolbar: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final period in _Period.values)
            ChoiceChip(
              label: Text(period.label),
              selected: period == _period,
              showCheckmark: false,
              onSelected: (_) => setState(() => _period = period),
            ),
        ],
      ),
      child: BlocBuilder<ShiftsHistoryCubit, ShiftsHistoryState>(
        builder: (context, state) => switch (state) {
          ShiftsHistoryInitial() || ShiftsHistoryLoading() => const Center(
            child: CircularProgressIndicator(),
          ),
          ShiftsHistoryError(:final message) => OrderHistoryErrorView(
            message: message,
            onRetry: () => context.read<ShiftsHistoryCubit>().loadFirst(),
          ),
          ShiftsHistoryLoaded() => _list(context, state),
        },
      ),
    );
  }

  Widget _list(BuildContext context, ShiftsHistoryLoaded state) {
    final since = _period.since(DateTime.now());
    final shifts = since == null
        ? state.items
        : state.items.where((s) => !s.openedAt.isBefore(since)).toList();
    final olderLoaded =
        since != null &&
        state.items.isNotEmpty &&
        state.items.last.openedAt.isBefore(since);
    final canLoadMore = state.hasNext && !olderLoaded;

    if (shifts.isEmpty && !canLoadMore) {
      return HistoryEmpty(
        icon: Icons.event_busy_outlined,
        text: since == null ? 'Змін ще не було' : 'За цей період змін немає',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: shifts.length + (canLoadMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == shifts.length) {
          return LoadMoreRow(
            loading: state.isLoadingMore,
            failed: state.loadMoreError,
            onMore: () => context.read<ShiftsHistoryCubit>().loadMore(),
          );
        }
        final shift = shifts[index];
        return _ShiftTile(
          shift: shift,
          selected: shift.id == widget.selectedId,
          onTap: () => widget.onPick(shift),
        );
      },
    );
  }
}

class _ShiftTile extends StatelessWidget {
  const _ShiftTile({
    required this.shift,
    required this.selected,
    required this.onTap,
  });

  final ShiftSummary shift;
  final bool selected;
  final VoidCallback onTap;

  static final _date = DateFormat('dd.MM.yyyy');
  static final _time = DateFormat('HH:mm');
  static final _dateTime = DateFormat('dd.MM HH:mm');

  String get _range {
    final opened = shift.openedAt;
    final closed = shift.closedAt;
    if (closed == null) return 'з ${_time.format(opened)}, триває';
    final sameDay =
        opened.year == closed.year &&
        opened.month == closed.month &&
        opened.day == closed.day;
    return sameDay
        ? '${_time.format(opened)} – ${_time.format(closed)}'
        : '${_dateTime.format(opened)} – ${_dateTime.format(closed)}';
  }

  @override
  Widget build(BuildContext context) {
    final status = Theme.of(context).extension<AppStatusColors>()!;
    return HistoryTile(
      title: _date.format(shift.openedAt),
      subtitle: 'Зміна №${shift.id} · $_range',
      selected: selected,
      onTap: onTap,
      trailing: shift.isOpen
          ? _Badge(
              text: 'Відкрита',
              background: status.success,
              foreground: status.onSuccess,
            )
          : const Icon(Icons.chevron_right),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          text,
          style: TextStyle(
            color: foreground,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
