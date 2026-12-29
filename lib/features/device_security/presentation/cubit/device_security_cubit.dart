import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:prro/features/device_security/domain/device_security_evaluator.dart';
import 'package:prro/features/device_security/domain/entities/device_security_issue.dart';
import 'package:prro/features/device_security/domain/repositories/device_security_probe_i.dart';
import 'package:prro/features/device_security/presentation/cubit/device_security_state.dart';

/// Owns the app-wide device security gate state.
///
/// Starts in [DeviceSecurityChecking] so the first frame can never expose the
/// app before the launch check completes.
class DeviceSecurityCubit extends Cubit<DeviceSecurityState> {
  DeviceSecurityCubit({required this._probe, this._bypassChecks = false})
    : super(const DeviceSecurityChecking());

  final DeviceSecurityProbeI _probe;
  final bool _bypassChecks;
  bool _inFlight = false;

  /// Runs the security probe.
  ///
  /// [showProgress] is used by the retry button to show the checking screen;
  /// a background re-check (app resumed) keeps the current screen visible
  /// while probing and only covers the app if the probe fails.
  Future<void> check({bool showProgress = false}) async {
    if (_inFlight) return;
    _inFlight = true;
    try {
      if (_bypassChecks) {
        if (state is! DeviceSecurityPassed) {
          emit(const DeviceSecurityPassed());
        }
        return;
      }

      if (showProgress && state is! DeviceSecurityChecking) {
        emit(const DeviceSecurityChecking());
      }

      final snapshot = await _probe.collect();
      if (isClosed) return;

      final issues = evaluateDeviceSecurity(snapshot);
      emit(
        issues.isEmpty
            ? const DeviceSecurityPassed()
            : DeviceSecurityBlocked(issues: issues),
      );
    } on Object {
      if (isClosed) return;
      emit(
        const DeviceSecurityBlocked(issues: [DeviceSecurityIssue.checkFailed]),
      );
    } finally {
      _inFlight = false;
    }
  }

  /// Re-checks in the background, e.g. when the app returns from the
  /// background. Keeps the current screen visible while probing.
  Future<void> recheck() => check();

  /// Re-checks from the blocking screen, showing progress while probe runs.
  Future<void> retry() => check(showProgress: true);
}
