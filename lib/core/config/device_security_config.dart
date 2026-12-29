/// Build-time configuration for the device security gate.
class DeviceSecurityConfig {
  DeviceSecurityConfig._();

  /// Debug-only escape hatch for development on emulators/desktop.
  ///
  /// Pass `--dart-define=SKIP_DEVICE_SECURITY=true`. It is honored only for
  /// debug builds; release builds always run the checks.
  static const String skipDefineName = 'SKIP_DEVICE_SECURITY';
  static const bool skipRequested = bool.fromEnvironment(skipDefineName);

  /// Whether checks may be bypassed for this build.
  ///
  /// Pure function so the release rule is unit-testable: even when the define
  /// is present, a non-debug build can never bypass the checks.
  static bool isBypassEnabled({
    required bool isDebug,
    bool skip = skipRequested,
  }) => isDebug && skip;
}
