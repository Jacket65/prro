/// Reasons the device fails the security gate.
enum DeviceSecurityIssue {
  unsupportedPlatform,
  unsupportedOsVersion,
  missingNfc,
  rootedDevice,
  jailbrokenDevice,
  developerModeEnabled,
  debugModeEnabled,

  /// The platform probe failed, so safety could not be established.
  checkFailed,
}
