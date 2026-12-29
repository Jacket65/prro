import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:prro/features/device_security/domain/entities/device_security_snapshot.dart';
import 'package:prro/features/device_security/domain/repositories/device_security_probe_i.dart';

/// Thrown when the platform could not answer the security probe.
class DeviceSecurityProbeException implements Exception {
  const DeviceSecurityProbeException(this.message);

  final String message;

  @override
  String toString() => 'DeviceSecurityProbeException: $message';
}

/// Method-channel implementation backed by the Android/iOS host code.
///
/// Unsupported targets (desktop/web, where no handler is registered) report
/// [DevicePlatform.unsupported] and are blocked by the evaluator unless the
/// debug-only bypass is enabled.
@LazySingleton(as: DeviceSecurityProbeI)
class PlatformDeviceSecurityProbe implements DeviceSecurityProbeI {
  static const MethodChannel channel = MethodChannel('prro/device_security');

  static const DeviceSecuritySnapshot _unsupportedSnapshot =
      DeviceSecuritySnapshot(
        platform: DevicePlatform.unsupported,
        osVersion: '',
        hasNfc: false,
        isCompromised: false,
        isDeveloperModeEnabled: false,
        isDebugModeEnabled: false,
      );

  @override
  Future<DeviceSecuritySnapshot> collect() async {
    try {
      final raw = await channel.invokeMapMethod<String, Object?>('collect');
      return _parse(raw);
    } on MissingPluginException {
      return _unsupportedSnapshot;
    } on PlatformException catch (e) {
      throw DeviceSecurityProbeException(e.message ?? e.code);
    }
  }

  DeviceSecuritySnapshot _parse(Map<String, Object?>? raw) {
    if (raw == null) return _unsupportedSnapshot;

    final platform = switch (raw['platform']) {
      'android' => DevicePlatform.android,
      'ios' => DevicePlatform.ios,
      _ => DevicePlatform.unsupported,
    };
    if (platform == DevicePlatform.unsupported) {
      return _unsupportedSnapshot;
    }

    final osVersion = raw['osVersion'];
    final sdkInt = raw['androidSdkInt'];
    return DeviceSecuritySnapshot(
      platform: platform,
      osVersion: osVersion is String ? osVersion : '',
      androidSdkInt: sdkInt is num ? sdkInt.toInt() : null,
      hasNfc: raw['hasNfc'] == true,
      isCompromised: raw['isCompromised'] == true,
      isDeveloperModeEnabled: raw['isDeveloperModeEnabled'] == true,
      isDebugModeEnabled: raw['isDebugModeEnabled'] == true,
    );
  }
}
