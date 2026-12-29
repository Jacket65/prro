import 'package:freezed_annotation/freezed_annotation.dart';

part 'device_security_snapshot.freezed.dart';

enum DevicePlatform { android, ios, unsupported }

/// Raw device facts collected from the platform for the security gate.
///
/// Policy (minimum OS versions, which facts are failures) lives in Dart so it
/// can be unit-tested; the native side only reports what the device says.
@Freezed(toJson: false)
abstract class DeviceSecuritySnapshot with _$DeviceSecuritySnapshot {
  const factory DeviceSecuritySnapshot({
    required DevicePlatform platform,

    /// Human-readable OS version reported by the platform.
    required String osVersion,
    required bool hasNfc,

    /// Rooted on Android, jailbroken on iOS.
    required bool isCompromised,
    required bool isDeveloperModeEnabled,
    required bool isDebugModeEnabled,

    /// Android API level, or `null` on other platforms.
    int? androidSdkInt,
  }) = _DeviceSecuritySnapshot;
}
