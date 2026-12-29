import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prro/features/device_security/data/services/platform_device_security_probe.dart';
import 'package:prro/features/device_security/domain/entities/device_security_snapshot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlatformDeviceSecurityProbe probe;

  setUp(() {
    probe = PlatformDeviceSecurityProbe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PlatformDeviceSecurityProbe.channel, null);
  });

  void answerWith(Map<String, Object?> payload) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PlatformDeviceSecurityProbe.channel, (
          call,
        ) async {
          expect(call.method, 'collect');
          return payload;
        });
  }

  test('parses the Android platform payload', () async {
    answerWith({
      'platform': 'android',
      'osVersion': '14',
      'androidSdkInt': 34,
      'hasNfc': true,
      'isCompromised': false,
      'isDeveloperModeEnabled': true,
      'isDebugModeEnabled': false,
    });

    final snapshot = await probe.collect();

    expect(snapshot.platform, DevicePlatform.android);
    expect(snapshot.osVersion, '14');
    expect(snapshot.androidSdkInt, 34);
    expect(snapshot.hasNfc, isTrue);
    expect(snapshot.isCompromised, isFalse);
    expect(snapshot.isDeveloperModeEnabled, isTrue);
    expect(snapshot.isDebugModeEnabled, isFalse);
  });

  test('parses the iOS platform payload', () async {
    answerWith({
      'platform': 'ios',
      'osVersion': '17.4',
      'hasNfc': true,
      'isCompromised': false,
      'isDeveloperModeEnabled': false,
      'isDebugModeEnabled': false,
    });

    final snapshot = await probe.collect();

    expect(snapshot.platform, DevicePlatform.ios);
    expect(snapshot.osVersion, '17.4');
    expect(snapshot.androidSdkInt, isNull);
    expect(snapshot.hasNfc, isTrue);
  });

  test('missing native handler maps to unsupported platform', () async {
    final snapshot = await probe.collect();

    expect(snapshot.platform, DevicePlatform.unsupported);
    expect(snapshot.hasNfc, isFalse);
  });

  test('platform errors throw DeviceSecurityProbeException', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PlatformDeviceSecurityProbe.channel, (
          call,
        ) async {
          throw PlatformException(code: 'probe_failed', message: 'boom');
        });

    expect(probe.collect, throwsA(isA<DeviceSecurityProbeException>()));
  });
}
