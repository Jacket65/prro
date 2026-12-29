import 'package:flutter_test/flutter_test.dart';
import 'package:prro/features/device_security/domain/device_security_evaluator.dart';
import 'package:prro/features/device_security/domain/entities/device_security_issue.dart';
import 'package:prro/features/device_security/domain/entities/device_security_snapshot.dart';

DeviceSecuritySnapshot _android({
  int sdkInt = 28,
  String osVersion = '9',
  bool hasNfc = true,
  bool isCompromised = false,
  bool isDeveloperModeEnabled = false,
  bool isDebugModeEnabled = false,
}) => DeviceSecuritySnapshot(
  platform: DevicePlatform.android,
  osVersion: osVersion,
  androidSdkInt: sdkInt,
  hasNfc: hasNfc,
  isCompromised: isCompromised,
  isDeveloperModeEnabled: isDeveloperModeEnabled,
  isDebugModeEnabled: isDebugModeEnabled,
);

DeviceSecuritySnapshot _ios({
  String osVersion = '17.4',
  bool hasNfc = true,
  bool isCompromised = false,
  bool isDeveloperModeEnabled = false,
  bool isDebugModeEnabled = false,
}) => DeviceSecuritySnapshot(
  platform: DevicePlatform.ios,
  osVersion: osVersion,
  hasNfc: hasNfc,
  isCompromised: isCompromised,
  isDeveloperModeEnabled: isDeveloperModeEnabled,
  isDebugModeEnabled: isDebugModeEnabled,
);

void main() {
  group('evaluateDeviceSecurity', () {
    test('Android 9 (API 28) with all conditions met passes', () {
      expect(evaluateDeviceSecurity(_android()), isEmpty);
    });

    test('Android API 27 fails the minimum version check', () {
      expect(evaluateDeviceSecurity(_android(sdkInt: 27, osVersion: '8.1')), [
        DeviceSecurityIssue.unsupportedOsVersion,
      ]);
    });

    test('Android falls back to the release version when SDK is absent', () {
      const snapshot = DeviceSecuritySnapshot(
        platform: DevicePlatform.android,
        osVersion: '9',
        hasNfc: true,
        isCompromised: false,
        isDeveloperModeEnabled: false,
        isDebugModeEnabled: false,
      );
      expect(evaluateDeviceSecurity(snapshot), isEmpty);
    });

    test('iOS 17.4 with all conditions met passes', () {
      expect(evaluateDeviceSecurity(_ios()), isEmpty);
    });

    test('iOS 17.4.1 and newer majors pass', () {
      expect(evaluateDeviceSecurity(_ios(osVersion: '17.4.1')), isEmpty);
      expect(evaluateDeviceSecurity(_ios(osVersion: '18.0')), isEmpty);
      expect(evaluateDeviceSecurity(_ios(osVersion: '26.1')), isEmpty);
    });

    test('iOS 17.3.1 fails the minimum version check', () {
      expect(evaluateDeviceSecurity(_ios(osVersion: '17.3.1')), [
        DeviceSecurityIssue.unsupportedOsVersion,
      ]);
    });

    test('unsupported platforms are rejected', () {
      const snapshot = DeviceSecuritySnapshot(
        platform: DevicePlatform.unsupported,
        osVersion: '',
        hasNfc: false,
        isCompromised: false,
        isDeveloperModeEnabled: false,
        isDebugModeEnabled: false,
      );
      expect(evaluateDeviceSecurity(snapshot), [
        DeviceSecurityIssue.unsupportedPlatform,
      ]);
    });

    test('missing NFC is reported', () {
      expect(evaluateDeviceSecurity(_android(hasNfc: false)), [
        DeviceSecurityIssue.missingNfc,
      ]);
    });

    test('rooted Android reports rootedDevice, jailbroken iOS jailbreak', () {
      expect(evaluateDeviceSecurity(_android(isCompromised: true)), [
        DeviceSecurityIssue.rootedDevice,
      ]);
      expect(evaluateDeviceSecurity(_ios(isCompromised: true)), [
        DeviceSecurityIssue.jailbrokenDevice,
      ]);
    });

    test('developer mode and debugging are separate failures', () {
      expect(evaluateDeviceSecurity(_android(isDeveloperModeEnabled: true)), [
        DeviceSecurityIssue.developerModeEnabled,
      ]);
      expect(evaluateDeviceSecurity(_android(isDebugModeEnabled: true)), [
        DeviceSecurityIssue.debugModeEnabled,
      ]);
      expect(
        evaluateDeviceSecurity(
          _android(isDeveloperModeEnabled: true, isDebugModeEnabled: true),
        ),
        [
          DeviceSecurityIssue.developerModeEnabled,
          DeviceSecurityIssue.debugModeEnabled,
        ],
      );
    });

    test('every failed condition is reported together', () {
      expect(
        evaluateDeviceSecurity(
          _android(
            sdkInt: 27,
            hasNfc: false,
            isCompromised: true,
            isDeveloperModeEnabled: true,
            isDebugModeEnabled: true,
          ),
        ),
        [
          DeviceSecurityIssue.unsupportedOsVersion,
          DeviceSecurityIssue.missingNfc,
          DeviceSecurityIssue.rootedDevice,
          DeviceSecurityIssue.developerModeEnabled,
          DeviceSecurityIssue.debugModeEnabled,
        ],
      );
    });
  });
}
