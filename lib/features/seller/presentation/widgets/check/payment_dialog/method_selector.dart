import 'package:material_ui/material_ui.dart';
import 'package:prro/core/domain/order.dart';

/// The cash/terminal method switch of the payment form.
class MethodSelector extends StatelessWidget {
  const MethodSelector({
    required this.method,
    required this.onChanged,
    this.terminalEnabled = true,
    this.locked = false,
    super.key,
  });

  final PaymentMethod method;
  final ValueChanged<PaymentMethod> onChanged;

  /// Whether the terminal option may be selected (release flag).
  final bool terminalEnabled;

  /// Whether changing the method is blocked (pinned attempt with unknown
  /// outcome).
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<PaymentMethod>(
      segments: [
        const ButtonSegment(
          value: PaymentMethod.cash,
          label: Text('Готівка', style: TextStyle(fontSize: 16)),
          icon: Icon(Icons.payments_outlined),
        ),
        ButtonSegment(
          value: PaymentMethod.terminal,
          label: const Text('Термінал', style: TextStyle(fontSize: 16)),
          icon: const Icon(Icons.credit_card),
          enabled: terminalEnabled,
        ),
      ],
      selected: {method},
      onSelectionChanged: locked ? null : (s) => onChanged(s.first),
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        ),
      ),
    );
  }
}
