import 'package:prro/features/device_security/domain/entities/device_security_issue.dart';
import 'package:prro/features/device_security/domain/entities/device_security_snapshot.dart';

/// Android 9 (API 28) is the minimum supported OS version.
const int minimumAndroidSdk = 28;

/// iOS 17.4 is the minimum supported OS version.
const int minimumIosMajor = 17;
const int minimumIosMinor = 4;

/// Evaluates raw platform facts against the acquirer device requirements.
///
/// Returns every failed condition (not just the first) so the blocking screen
/// can tell the cashier everything that needs fixing before retrying.
List<DeviceSecurityIssue> evaluateDeviceSecurity(
  DeviceSecuritySnapshot snapshot,
) {
  if (snapshot.platform == DevicePlatform.unsupported) {
    return const <DeviceSecurityIssue>[DeviceSecurityIssue.unsupportedPlatform];
  }

  final issues = <DeviceSecurityIssue>[];
  if (!_isOsSupported(snapshot)) {
    issues.add(DeviceSecurityIssue.unsupportedOsVersion);
  }
  if (!snapshot.hasNfc) {
    issues.add(DeviceSecurityIssue.missingNfc);
  }
  if (snapshot.isCompromised) {
    issues.add(
      snapshot.platform == DevicePlatform.ios
          ? DeviceSecurityIssue.jailbrokenDevice
          : DeviceSecurityIssue.rootedDevice,
    );
  }
  if (snapshot.isDeveloperModeEnabled) {
    issues.add(DeviceSecurityIssue.developerModeEnabled);
  }
  if (snapshot.isDebugModeEnabled) {
    issues.add(DeviceSecurityIssue.debugModeEnabled);
  }
  return issues;
}

bool _isOsSupported(DeviceSecuritySnapshot snapshot) {
  return switch (snapshot.platform) {
    DevicePlatform.android => _isAndroidVersionSupported(snapshot),
    DevicePlatform.ios => _isIosVersionSupported(snapshot.osVersion),
    DevicePlatform.unsupported => false,
  };
}

bool _isAndroidVersionSupported(DeviceSecuritySnapshot snapshot) {
  final sdkInt = snapshot.androidSdkInt;
  if (sdkInt != null) return sdkInt >= minimumAndroidSdk;

  // Fallback for fixtures that only carry the release string (e.g. "9").
  final major = int.tryParse(snapshot.osVersion.split('.').first);
  return major != null && major >= 9;
}

bool _isIosVersionSupported(String version) {
  final parts = version.split('.');
  if (parts.isEmpty) return false;
  final major = int.tryParse(parts[0]);
  if (major == null) return false;
  if (major != minimumIosMajor) return major > minimumIosMajor;
  final minor = parts.length > 1 ? int.tryParse(parts[1]) : 0;
  if (minor == null) return false;
  return minor >= minimumIosMinor;
}
