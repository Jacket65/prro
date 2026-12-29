import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/device_security/domain/entities/device_security_issue.dart';
import 'package:prro/features/device_security/presentation/cubit/device_security_cubit.dart';

/// Full-screen cover shown while the initial probe (or a retry) is in flight.
class DeviceSecurityCheckingScreen extends StatelessWidget {
  const DeviceSecurityCheckingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                'Перевірка безпеки пристрою…',
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen blocker listing every failed condition and how to fix it.
class DeviceSecurityBlockedScreen extends StatelessWidget {
  const DeviceSecurityBlockedScreen({required this.issues, super.key});

  final List<DeviceSecurityIssue> issues;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.gpp_maybe_outlined,
                    size: 56,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Пристрій не відповідає вимогам безпеки',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Робота застосунку заблокована, доки умови безпеки '
                    'не буде виконано.',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  for (final issue in issues)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _IssueCard(issue: issue),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () =>
                        context.read<DeviceSecurityCubit>().retry(),
                    child: const Text('Перевірити ще раз'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IssueCard extends StatelessWidget {
  const _IssueCard({required this.issue});

  final DeviceSecurityIssue issue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final copy = _issueCopy(issue);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy.title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(copy.instruction, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _IssueCopy {
  const _IssueCopy(this.title, this.instruction);

  final String title;
  final String instruction;
}

_IssueCopy _issueCopy(DeviceSecurityIssue issue) => switch (issue) {
  DeviceSecurityIssue.unsupportedPlatform => const _IssueCopy(
    'Непідтримувана платформа',
    'Застосунок працює лише на Android 9 або новішому та iOS 17.4 або '
        'новішій.',
  ),
  DeviceSecurityIssue.unsupportedOsVersion => const _IssueCopy(
    'Непідтримувана версія операційної системи',
    'Потрібен Android 9 або новіший / iOS 17.4 або новіша. '
        'Оновіть операційну систему пристрою.',
  ),
  DeviceSecurityIssue.missingNfc => const _IssueCopy(
    'На пристрої немає NFC-модуля',
    'Для оплати карткою потрібен пристрій із NFC. '
        'Використовуйте пристрій з NFC-модулем.',
  ),
  DeviceSecurityIssue.rootedDevice => const _IssueCopy(
    'Пристрій має root-права',
    'Використовуйте пристрій без root-прав.',
  ),
  DeviceSecurityIssue.jailbrokenDevice => const _IssueCopy(
    'На пристрої виявлено jailbreak',
    'Використовуйте пристрій без jailbreak.',
  ),
  DeviceSecurityIssue.developerModeEnabled => const _IssueCopy(
    'Увімкнено режим розробника',
    'Вимкніть режим розробника в налаштуваннях пристрою.',
  ),
  DeviceSecurityIssue.debugModeEnabled => const _IssueCopy(
    'Увімкнено налагодження',
    'Вимкніть налагодження USB/ADB у налаштуваннях пристрою.',
  ),
  DeviceSecurityIssue.checkFailed => const _IssueCopy(
    'Не вдалося перевірити безпеку пристрою',
    'Спробуйте ще раз. Якщо помилка повторюється, перезапустіть '
        'застосунок.',
  ),
};
