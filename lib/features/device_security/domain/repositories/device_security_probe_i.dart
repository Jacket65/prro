import 'package:prro/features/device_security/domain/entities/device_security_snapshot.dart';

/// Collects the raw device-security facts from the host platform.
abstract interface class DeviceSecurityProbeI {
  Future<DeviceSecuritySnapshot> collect();
}
