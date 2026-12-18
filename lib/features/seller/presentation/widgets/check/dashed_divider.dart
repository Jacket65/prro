import 'package:material_ui/material_ui.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';

/// The receipt's perforation: the till's identity motif (DESIGN.md, «Каса»).
class DashedDivider extends StatelessWidget {
  const DashedDivider({super.key, this.height = 1});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: const CustomPaint(painter: _DashPainter()),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  static const _dash = 6.0;
  static const _gap = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = TillColors.inkMuted.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += _dash + _gap) {
      final end = (x + _dash).clamp(0, size.width).toDouble();
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => false;
}
