import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';

String formatMoney(Decimal value) => '${value.toStringAsFixed(2)} ₴';

/// Below this content width (a tablet in portrait) the multi-column sections
/// show one column at a time, and the outer padding shrinks.
const double kSplitWidth = 900;

EdgeInsets sectionPadding(double width) =>
    EdgeInsets.all(width < kSplitWidth ? 12 : 20);

/// Below this window width (a phone) the sidebar moves into a drawer and the
/// header takes two rows.
const double kPhoneWidth = 600;

/// [sectionPadding] for a section that has no [LayoutBuilder] of its own:
/// the content width is the window minus the sidebar (none on a phone, a
/// 76 px rail below 1100 px, 248 px above).
EdgeInsets sectionPaddingOf(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  final sidebar = width < kPhoneWidth
      ? 0
      : width < 1100
      ? 76
      : 248;
  return sectionPadding(width - sidebar);
}

/// Parses a user-typed decimal, accepting a comma as the separator.
Decimal? parseInput(String text) =>
    Decimal.tryParse(text.trim().replaceAll(',', '.'));

/// A white rounded surface with a hairline border: every block of the panel
/// sits on one.
class PanelCard extends StatelessWidget {
  const PanelCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: PanelColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PanelColors.border),
      ),
      child: child,
    );
  }
}

/// The title row of a card or a column: a heading, an optional counter next
/// to it, and the actions on the right. Explanations belong in tooltips and
/// empty states, not under every heading.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    required this.title,
    this.count,
    this.actions = const [],
    this.onBack,
    super.key,
  });

  final String title;
  final int? count;
  final List<Widget> actions;

  /// Shows a back arrow before the title (single-column mode).
  final VoidCallback? onBack;

  /// Below this width the actions move to their own row under the title,
  /// so two labelled buttons never squeeze it out (a phone).
  static const double _stackWidth = 420;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            actions.isNotEmpty && constraints.maxWidth < _stackWidth;
        final row = _row(withActions: !stacked);
        if (!stacked) return row;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row,
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        );
      },
    );
  }

  Widget _row({required bool withActions}) {
    return Row(
      children: [
        if (onBack != null)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: IconButton(
              tooltip: 'Назад',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
            ),
          ),
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: PanelColors.text,
                  ),
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 8),
                Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: PanelColors.muted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (withActions)
          for (final (index, action) in actions.indexed) ...[
            if (index > 0) const SizedBox(width: 8),
            action,
          ],
      ],
    );
  }
}

/// A small coloured label (role, status, flag).
class Pill extends StatelessWidget {
  const Pill(this.label, {this.color = PanelColors.primary, super.key});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// A round avatar with a person's initials.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {this.size = 40, super.key});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: PanelColors.accentSoft,
      foregroundColor: PanelColors.accent,
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A centered icon with a line of text, for empty lists and blank panes.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.text,
    this.action,
    super.key,
  });

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: PanelColors.border),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: PanelColors.muted),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({required this.error, required this.onRetry, super.key});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off_outlined,
      text: 'Не вдалося завантажити дані.\n$error',
      action: OutlinedButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: const Text('Спробувати ще раз'),
      ),
    );
  }
}

/// A [FutureBuilder] that keeps the previous data on screen while a reload
/// runs (with a thin progress bar on top), so a refresh after an edit does not
/// flash a spinner.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    required this.future,
    required this.builder,
    required this.onRetry,
    super.key,
  });

  final Future<T>? future;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        final waiting = snapshot.connectionState == ConnectionState.waiting;
        if (snapshot.hasError && !waiting) {
          return ErrorState(error: snapshot.error!, onRetry: onRetry);
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return Stack(
          children: [
            Positioned.fill(child: builder(context, snapshot.requireData)),
            if (waiting)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(minHeight: 2),
              ),
          ],
        );
      },
    );
  }
}

/// A row-level menu with the usual edit/delete pair.
class RowMenu extends StatelessWidget {
  const RowMenu({this.onEdit, this.onDelete, this.editLabel, super.key});

  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final String? editLabel;

  @override
  Widget build(BuildContext context) {
    if (onEdit == null && onDelete == null) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: 'Дії',
      icon: const Icon(Icons.more_horiz, color: PanelColors.muted),
      onSelected: (value) =>
          value == 'edit' ? onEdit?.call() : onDelete?.call(),
      itemBuilder: (_) => [
        if (onEdit != null)
          PopupMenuItem(
            value: 'edit',
            child: ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(editLabel ?? 'Редагувати'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        if (onDelete != null)
          const PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: Icon(Icons.delete_outline, color: PanelColors.danger),
              title: Text(
                'Видалити',
                style: TextStyle(color: PanelColors.danger),
              ),
              contentPadding: EdgeInsets.zero,
            ),
          ),
      ],
    );
  }
}

/// Numbers that line up in a column.
const kTabular = [FontFeature.tabularFigures()];

/// One column of a [PanelTable]: its header, share of the width, and whether
/// it holds numbers (right-aligned).
class PanelColumn {
  const PanelColumn(this.label, {this.flex = 1, this.numeric = false});

  final String label;
  final int flex;
  final bool numeric;
}

/// A dense table: a muted header row, hairline separators, one row per item.
/// Cells are plain widgets, so a row can hold a pill or a two-line name.
/// [trailing] is a fixed-width slot per row for its menu.
///
/// With [shrinkWrap] the rows are laid out in place (for a table inside a
/// scrolling page); otherwise the table fills its parent and scrolls itself.
class PanelTable extends StatelessWidget {
  const PanelTable({
    required this.columns,
    required this.rows,
    this.trailing,
    this.trailingWidth = 40,
    this.onTap,
    this.shrinkWrap = false,
    super.key,
  });

  final List<PanelColumn> columns;
  final List<List<Widget>> rows;
  final Widget Function(int index)? trailing;

  /// Fixed, not a flex share: row buttons keep their 48 px touch target on a
  /// tablet however narrow the table gets.
  final double trailingWidth;
  final ValueChanged<int>? onTap;
  final bool shrinkWrap;

  Widget _row(List<Widget> cells, {Widget? end, VoidCallback? onTap}) {
    final row = Container(
      // A row that does something keeps a 44 px touch target.
      constraints: BoxConstraints(minHeight: onTap == null ? 0 : 44),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          for (final (i, column) in columns.indexed)
            Expanded(
              flex: column.flex,
              child: Align(
                alignment: column.numeric
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: cells[i],
              ),
            ),
          if (trailing != null) SizedBox(width: trailingWidth, child: end),
        ],
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }

  @override
  Widget build(BuildContext context) {
    const headStyle = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      color: PanelColors.muted,
    );
    final header = _row([
      for (final c in columns) Text(c.label.toUpperCase(), style: headStyle),
    ]);
    Widget item(int i) => _row(
      rows[i],
      end: trailing?.call(i),
      onTap: onTap == null ? null : () => onTap!(i),
    );
    if (shrinkWrap) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const Divider(),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(),
            item(i),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const Divider(),
        Expanded(
          child: ListView.separated(
            itemCount: rows.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (_, i) => item(i),
          ),
        ),
      ],
    );
  }
}

/// A list row inside a pane: selectable, with an optional trailing widget.
class PaneTile extends StatelessWidget {
  const PaneTile({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.trailing,
    this.selected = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: selected ? PanelColors.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.fromLTRB(10, 7, 2, 7),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: PanelColors.text,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: PanelColors.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A [Switch] with a name a screen reader announces ("Показувати в меню:
/// Лате, увімкнено"), not just "switch, on". The name is not drawn: the row
/// around the switch already shows it.
class LabeledSwitch extends StatelessWidget {
  const LabeledSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        label: label,
        child: Switch(value: value, onChanged: onChanged),
      ),
    );
  }
}
