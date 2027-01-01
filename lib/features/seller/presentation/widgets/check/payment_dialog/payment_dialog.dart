import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/config/payment_config.dart';
import 'package:prro/core/domain/order.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/seller/presentation/bloc/orders/orders_bloc.dart';
import 'package:prro/features/seller/presentation/widgets/check/payment_dialog/form_view.dart';
import 'package:prro/features/seller/presentation/widgets/check/payment_dialog/processing_view.dart';
import 'package:prro/features/seller/presentation/widgets/check/payment_dialog/success_view.dart';

/// The payment modal: one dialog for both methods (cash and terminal), the
/// three result states (form, processing, success) and the error retry.
///
/// The persisted payment attempt owns the idempotency key and method; this
/// dialog never mints a key per click/instance. The state lives here (method,
/// tender text); the views are pure functions of it and live in sibling files.
class PaymentDialog extends StatefulWidget {
  const PaymentDialog({
    required this.totalKopecks,
    required this.attemptId,
    this.initialMethod = PaymentMethod.cash,
    this.attemptLocked = false,
    this.terminalPaymentsEnabled = PaymentConfig.defaultTerminalPaymentsEnabled,
    super.key,
  });

  /// Client-side total at the moment the dialog opened. Treated as the
  /// "to charge" figure for input/validation UX; the authoritative total
  /// comes back inside the receipt after the order is processed.
  final int totalKopecks;

  /// The active attempt whose key/method/cart snapshot this dialog uses.
  final String attemptId;

  /// The attempt's stored method (draft selection or pinned method).
  final PaymentMethod initialMethod;

  /// True when the attempt is pinned (unknown outcome) and its method must not
  /// change.
  final bool attemptLocked;

  /// Release flag: when false the terminal option is disabled.
  final bool terminalPaymentsEnabled;

  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  late final TextEditingController _cashController;
  late PaymentMethod _method;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialMethod;
    _method =
        !widget.attemptLocked &&
            !widget.terminalPaymentsEnabled &&
            initial == PaymentMethod.terminal
        ? PaymentMethod.cash
        : initial;
    _cashController = TextEditingController(
      text: formatAmount(widget.totalKopecks),
    );
  }

  @override
  void dispose() {
    _cashController.dispose();
    super.dispose();
  }

  int get _tenderedKopecks => switch (_method) {
    PaymentMethod.cash => kopecksFromString(_cashController.text),
    PaymentMethod.terminal => widget.totalKopecks,
  };

  int get _changeKopecks {
    final diff = _tenderedKopecks - widget.totalKopecks;
    return diff < 0 ? 0 : diff;
  }

  bool get _canPay {
    if (widget.totalKopecks <= 0) return false;
    if (_method == PaymentMethod.terminal && !widget.terminalPaymentsEnabled) {
      return false;
    }
    return switch (_method) {
      PaymentMethod.cash => _tenderedKopecks >= widget.totalKopecks,
      PaymentMethod.terminal => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OrdersBloc, OrdersState>(
      listener: (context, state) {},
      builder: (context, state) {
        final isProcessing = state is OrdersPaymentProcessing;
        final isSuccess = state is OrdersPaymentSuccess;
        final isUnresolved = state is OrdersUnresolved;
        final methodLocked = widget.attemptLocked || isUnresolved;
        final errorMessage = switch (state) {
          OrdersError(:final message) => message,
          OrdersUnresolved(:final message) => message,
          _ => null,
        };

        return PopScope(
          canPop:
              !isProcessing && !isSuccess, // Block dismissal while processing
          child: Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            insetPadding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 20,
                  ),
                  child: isSuccess
                      ? SuccessView(receipt: state.receipt)
                      : isProcessing
                      ? ProcessingView(
                          method: state.method,
                          totalKopecks: widget.totalKopecks,
                          onCancel: state.method == PaymentMethod.terminal
                              ? () => context.read<OrdersBloc>().add(
                                  const CancelPayment(),
                                )
                              : null,
                        )
                      : ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _cashController,
                          builder: (context, _, _) {
                            return FormView(
                              totalKopecks: widget.totalKopecks,
                              method: _method,
                              onMethodChanged: _onMethodChanged,
                              cashController: _cashController,
                              changeKopecks: _changeKopecks,
                              canPay: _canPay,
                              errorMessage: errorMessage,
                              onCancel: () => Navigator.of(context).pop(),
                              onPay: _onPay,
                              terminalEnabled: widget.terminalPaymentsEnabled,
                              terminalUnavailableMessage:
                                  widget.terminalPaymentsEnabled
                                  ? null
                                  : PaymentConfig.terminalUnavailableMessage,
                              methodLocked: methodLocked,
                              methodLockMessage: methodLocked
                                  ? 'Спосіб оплати заблоковано, доки результат '
                                        'оплати невідомий.'
                                  : null,
                            );
                          },
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _onMethodChanged(PaymentMethod method) {
    if (method == PaymentMethod.terminal && !widget.terminalPaymentsEnabled) {
      return;
    }
    setState(() => _method = method);
    final bloc = context.read<OrdersBloc>();
    final attemptId = bloc.activeAttempt?.attemptId ?? widget.attemptId;
    unawaited(bloc.updatePaymentMethod(attemptId, method));
  }

  void _onPay() {
    final bloc = context.read<OrdersBloc>();
    final attemptId = bloc.activeAttempt?.attemptId ?? widget.attemptId;
    bloc.add(
      PayOrder(
        attemptId: attemptId,
        method: _method,
        tenderedKopecks: _tenderedKopecks,
      ),
    );
  }
}
