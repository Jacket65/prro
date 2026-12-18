import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';
import 'package:prro/features/seller/presentation/widgets/check/check_body.dart';
import 'package:prro/features/seller/presentation/widgets/check/check_pay_button.dart';
import 'package:prro/features/seller/presentation/widgets/check/check_price.dart';
import 'package:prro/features/seller/presentation/widgets/check/dashed_divider.dart';
import 'package:prro/features/seller/presentation/widgets/check/pending_order_banner.dart';

/// The check: a strip of receipt paper with the lines, the total and the pay
/// button. On a phone the pay button sits outside it (pinned under both
/// tabs), so [showPayButton] lets the layout leave it out.
class CheckColumn extends StatelessWidget {
  const CheckColumn({super.key, this.showPayButton = true, this.width});

  final bool showPayButton;

  /// Fixed width on a wide screen; `null` fills the parent (phone tab).
  final double? width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: TillColors.paper,
        border: Border(right: BorderSide(color: TillColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CheckHeader(),
          const DashedDivider(),
          // Inside this column, not the layout, so it shows in both the
          // narrow and the wide arrangement.
          const PendingOrderBanner(),
          const Expanded(child: CheckBody()),
          const DashedDivider(),
          const CheckPrice(),
          if (showPayButton)
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: CheckPayButton(),
            ),
        ],
      ),
    );
  }
}

class _CheckHeader extends StatelessWidget {
  const _CheckHeader();

  @override
  Widget build(BuildContext context) {
    final stamp = DateFormat('dd.MM · HH:mm').format(DateTime.now());
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Чек',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: TillColors.ink,
              ),
            ),
          ),
          Text(
            stamp,
            style: const TextStyle(fontSize: 14, color: TillColors.inkMuted),
          ),
        ],
      ),
    );
  }
}
