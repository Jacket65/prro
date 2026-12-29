import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/device_security/presentation/cubit/device_security_cubit.dart';
import 'package:prro/features/device_security/presentation/cubit/device_security_state.dart';
import 'package:prro/features/device_security/presentation/widgets/device_security_blocking_screen.dart';

/// Keeps the app covered until the device passes the security checks, and
/// re-checks whenever the app returns from the background.
///
/// The underlying [child] is always kept in the tree under the overlay, so a
/// block/unblock cycle never disposes the navigator or loses the current cart
/// and in-progress sale.
class DeviceSecurityGate extends StatefulWidget {
  const DeviceSecurityGate({required this.child, super.key});

  final Widget child;

  @override
  State<DeviceSecurityGate> createState() => _DeviceSecurityGateState();
}

class _DeviceSecurityGateState extends State<DeviceSecurityGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(context.read<DeviceSecurityCubit>().recheck());
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<DeviceSecurityCubit>().state;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (state is DeviceSecurityChecking)
          Positioned.fill(
            child: _blockingOverlay(const DeviceSecurityCheckingScreen()),
          ),
        if (state is DeviceSecurityBlocked)
          Positioned.fill(
            child: _blockingOverlay(
              DeviceSecurityBlockedScreen(issues: state.issues),
            ),
          ),
      ],
    );
  }

  /// Opaque to pointer, focus, semantics, and back navigation so nothing under
  /// the cover can be operated while blocked.
  Widget _blockingOverlay(Widget child) => BlockSemantics(
    child: ExcludeFocus(
      child: PopScope(
        canPop: false,
        child: Listener(behavior: HitTestBehavior.opaque, child: child),
      ),
    ),
  );
}
