import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prro/features/device_security/domain/entities/device_security_issue.dart';
import 'package:prro/features/device_security/domain/entities/device_security_snapshot.dart';
import 'package:prro/features/device_security/domain/repositories/device_security_probe_i.dart';
import 'package:prro/features/device_security/presentation/cubit/device_security_cubit.dart';
import 'package:prro/features/device_security/presentation/cubit/device_security_state.dart';

class MockDeviceSecurityProbe extends Mock implements DeviceSecurityProbeI {}

DeviceSecuritySnapshot _goodAndroid() => const DeviceSecuritySnapshot(
  platform: DevicePlatform.android,
  osVersion: '14',
  androidSdkInt: 34,
  hasNfc: true,
  isCompromised: false,
  isDeveloperModeEnabled: false,
  isDebugModeEnabled: false,
);

DeviceSecuritySnapshot _badAndroid() => const DeviceSecuritySnapshot(
  platform: DevicePlatform.android,
  osVersion: '14',
  androidSdkInt: 34,
  hasNfc: true,
  isCompromised: false,
  isDeveloperModeEnabled: true,
  isDebugModeEnabled: false,
);

void main() {
  late MockDeviceSecurityProbe probe;
  late DeviceSecurityCubit cubit;

  setUp(() {
    probe = MockDeviceSecurityProbe();
    cubit = DeviceSecurityCubit(probe: probe);
  });

  tearDown(() async {
    await cubit.close();
  });

  test('starts in the checking state', () {
    expect(cubit.state, const DeviceSecurityChecking());
  });

  test('a passing probe emits DeviceSecurityPassed', () async {
    when(probe.collect).thenAnswer((_) async => _goodAndroid());

    await cubit.check();

    expect(cubit.state, const DeviceSecurityPassed());
  });

  test('a failing probe emits the concrete issues', () async {
    when(probe.collect).thenAnswer((_) async => _badAndroid());

    await cubit.check();

    expect(
      cubit.state,
      const DeviceSecurityBlocked(
        issues: [DeviceSecurityIssue.developerModeEnabled],
      ),
    );
  });

  test('a probe error blocks with checkFailed', () async {
    when(probe.collect).thenThrow(Exception('channel broken'));

    await cubit.check();

    expect(
      cubit.state,
      const DeviceSecurityBlocked(issues: [DeviceSecurityIssue.checkFailed]),
    );
  });

  test('debug bypass passes without calling the probe', () async {
    final bypassCubit = DeviceSecurityCubit(probe: probe, bypassChecks: true);
    addTearDown(bypassCubit.close);

    await bypassCubit.check();

    expect(bypassCubit.state, const DeviceSecurityPassed());
    verifyNever(probe.collect);
  });

  test('retry shows the checking state before the new result', () async {
    when(probe.collect).thenAnswer((_) async => _badAndroid());
    await cubit.check();
    expect(cubit.state, isA<DeviceSecurityBlocked>());

    reset(probe);
    when(probe.collect).thenAnswer((_) async => _goodAndroid());

    final states = <DeviceSecurityState>[];
    final subscription = cubit.stream.listen(states.add);
    await cubit.retry();
    await pumpEventQueue();
    await subscription.cancel();

    expect(states, [
      const DeviceSecurityChecking(),
      const DeviceSecurityPassed(),
    ]);
  });

  test(
    'recheck keeps the current state while the probe is in flight',
    () async {
      when(probe.collect).thenAnswer((_) async => _goodAndroid());
      await cubit.check();
      expect(cubit.state, const DeviceSecurityPassed());

      final completer = Completer<DeviceSecuritySnapshot>();
      reset(probe);
      when(probe.collect).thenAnswer((_) => completer.future);

      final recheck = cubit.recheck();
      expect(cubit.state, const DeviceSecurityPassed());

      completer.complete(_badAndroid());
      await recheck;

      expect(
        cubit.state,
        const DeviceSecurityBlocked(
          issues: [DeviceSecurityIssue.developerModeEnabled],
        ),
      );
    },
  );

  test('a second check is ignored while one is in flight', () async {
    final completer = Completer<DeviceSecuritySnapshot>();
    when(probe.collect).thenAnswer((_) => completer.future);

    final first = cubit.check();
    await cubit.retry();
    expect(cubit.state, const DeviceSecurityChecking());

    completer.complete(_goodAndroid());
    await first;

    verify(probe.collect).called(1);
    expect(cubit.state, const DeviceSecurityPassed());
  });
}
