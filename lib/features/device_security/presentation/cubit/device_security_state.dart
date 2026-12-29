import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:prro/features/device_security/domain/entities/device_security_issue.dart';

part 'device_security_state.freezed.dart';

sealed class DeviceSecurityState {
  const DeviceSecurityState();
}

/// A probe is in flight; the app must stay covered until it finishes.
@Freezed(toJson: false)
class DeviceSecurityChecking extends DeviceSecurityState
    with _$DeviceSecurityChecking {
  const DeviceSecurityChecking();
}

/// All checks passed; the app is usable.
@Freezed(toJson: false)
class DeviceSecurityPassed extends DeviceSecurityState
    with _$DeviceSecurityPassed {
  const DeviceSecurityPassed();
}

/// One or more checks failed; the app is covered until a retry passes.
@Freezed(toJson: false)
class DeviceSecurityBlocked extends DeviceSecurityState
    with _$DeviceSecurityBlocked {
  const DeviceSecurityBlocked({required this.issues});

  final List<DeviceSecurityIssue> issues;
}
