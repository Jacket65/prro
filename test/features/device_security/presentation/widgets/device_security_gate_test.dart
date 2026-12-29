import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prro/features/device_security/domain/entities/device_security_snapshot.dart';
import 'package:prro/features/device_security/domain/repositories/device_security_probe_i.dart';
import 'package:prro/features/device_security/presentation/cubit/device_security_cubit.dart';
import 'package:prro/features/device_security/presentation/widgets/device_security_gate.dart';

class MockDeviceSecurityProbe extends Mock implements DeviceSecurityProbeI {}

DeviceSecuritySnapshot _goodSnapshot() => const DeviceSecuritySnapshot(
  platform: DevicePlatform.android,
  osVersion: '14',
  androidSdkInt: 34,
  hasNfc: true,
  isCompromised: false,
  isDeveloperModeEnabled: false,
  isDebugModeEnabled: false,
);

DeviceSecuritySnapshot _badSnapshot({
  bool hasNfc = true,
  bool isCompromised = false,
  bool isDeveloperModeEnabled = false,
  bool isDebugModeEnabled = false,
  int sdkInt = 34,
}) => DeviceSecuritySnapshot(
  platform: DevicePlatform.android,
  osVersion: '14',
  androidSdkInt: sdkInt,
  hasNfc: hasNfc,
  isCompromised: isCompromised,
  isDeveloperModeEnabled: isDeveloperModeEnabled,
  isDebugModeEnabled: isDebugModeEnabled,
);

Widget _host(DeviceSecurityCubit cubit) => MaterialApp(
  home: BlocProvider<DeviceSecurityCubit>.value(
    value: cubit,
    child: const DeviceSecurityGate(child: _Counter()),
  ),
);

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _value = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Лічильник: $_value'),
            TextButton(
              onPressed: () => setState(() => _value++),
              child: const Text('Додати'),
            ),
          ],
        ),
      ),
    );
  }
}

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

  testWidgets('covers the app while the launch check is in flight', (
    tester,
  ) async {
    final completer = Completer<DeviceSecuritySnapshot>();
    when(probe.collect).thenAnswer((_) => completer.future);

    await tester.pumpWidget(_host(cubit));
    unawaited(cubit.check());
    await tester.pump();

    expect(find.text('Перевірка безпеки пристрою…'), findsOneWidget);
    expect(find.text('Лічильник: 0'), findsOneWidget);

    completer.complete(_goodSnapshot());
    await tester.pumpAndSettle();

    expect(find.text('Перевірка безпеки пристрою…'), findsNothing);
    expect(find.text('Лічильник: 0'), findsOneWidget);
  });

  testWidgets('blocks before login with a specific reason and retry button', (
    tester,
  ) async {
    when(
      probe.collect,
    ).thenAnswer((_) async => _badSnapshot(isDeveloperModeEnabled: true));

    await tester.pumpWidget(_host(cubit));
    await cubit.check();
    await tester.pumpAndSettle();

    expect(find.text('Увімкнено режим розробника'), findsOneWidget);
    expect(
      find.text('Вимкніть режим розробника в налаштуваннях пристрою.'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(FilledButton, 'Перевірити ще раз'),
      findsOneWidget,
    );

    // Nothing under the blocker can be tapped, including the current sale UI.
    await tester.tap(find.text('Додати'), warnIfMissed: false);
    await tester.pump();
    expect(find.text('Лічильник: 0'), findsOneWidget);

    reset(probe);
    when(probe.collect).thenAnswer((_) async => _goodSnapshot());
    await tester.tap(find.text('Перевірити ще раз'));
    await tester.pumpAndSettle();

    expect(find.text('Увімкнено режим розробника'), findsNothing);
    expect(find.text('Перевірити ще раз'), findsNothing);
    expect(find.text('Лічильник: 0'), findsOneWidget);

    await tester.tap(find.text('Додати'));
    await tester.pump();
    expect(find.text('Лічильник: 1'), findsOneWidget);
  });

  testWidgets('lists every failed condition with its own explanation', (
    tester,
  ) async {
    when(probe.collect).thenAnswer(
      (_) async => _badSnapshot(
        sdkInt: 27,
        hasNfc: false,
        isCompromised: true,
        isDeveloperModeEnabled: true,
        isDebugModeEnabled: true,
      ),
    );

    await tester.pumpWidget(_host(cubit));
    await cubit.check();
    await tester.pumpAndSettle();

    for (final title in [
      'Непідтримувана версія операційної системи',
      'На пристрої немає NFC-модуля',
      'Пристрій має root-права',
      'Увімкнено режим розробника',
      'Увімкнено налагодження',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
  });

  testWidgets('rechecks on resume, blocks, and keeps the current sale', (
    tester,
  ) async {
    when(probe.collect).thenAnswer((_) async => _goodSnapshot());

    await tester.pumpWidget(_host(cubit));
    await cubit.check();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Додати'));
    await tester.pump();
    expect(find.text('Лічильник: 1'), findsOneWidget);

    reset(probe);
    when(probe.collect).thenAnswer((_) async => _badSnapshot(hasNfc: false));
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('На пристрої немає NFC-модуля'), findsOneWidget);
    expect(find.text('Лічильник: 1'), findsOneWidget);

    reset(probe);
    when(probe.collect).thenAnswer((_) async => _goodSnapshot());
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('На пристрої немає NFC-модуля'), findsNothing);
    expect(find.text('Лічильник: 1'), findsOneWidget);
  });
}
