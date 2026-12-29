import 'package:flutter_test/flutter_test.dart';
import 'package:prro/core/config/device_security_config.dart';

void main() {
  group('DeviceSecurityConfig.isBypassEnabled', () {
    test('debug build can skip checks when the define is passed', () {
      expect(
        DeviceSecurityConfig.isBypassEnabled(isDebug: true, skip: true),
        isTrue,
      );
    });

    test('debug build runs checks by default', () {
      expect(DeviceSecurityConfig.isBypassEnabled(isDebug: true), isFalse);
    });

    test('release build cannot skip checks, even with the define', () {
      expect(
        DeviceSecurityConfig.isBypassEnabled(isDebug: false, skip: true),
        isFalse,
      );
      expect(DeviceSecurityConfig.isBypassEnabled(isDebug: false), isFalse);
    });

    test('define is not requested in a plain build', () {
      expect(DeviceSecurityConfig.skipRequested, isFalse);
    });
  });
}
