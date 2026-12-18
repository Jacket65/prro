import 'package:material_ui/material_ui.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';

/// The payment error banner. The message is already seller-facing wording
/// (it comes from the payment boundary); this view only frames it.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TillColors.dangerSurface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: TillColors.danger),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: TillColors.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: TillColors.danger, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
