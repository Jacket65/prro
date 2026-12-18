import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/network/api_exception.dart';
import 'package:prro/features/admin/data/panel/admin_panel_api.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// Backend defect B2: editing or deleting a user always fails with a 400 that
/// carries neither a code nor a message, so the panel names the cause itself.
String? _describeStaffChange(Object error) =>
    error is ApiException &&
        error.statusCode == 400 &&
        (error.code ?? '').isEmpty
    ? 'Сервер поки не приймає зміну й видалення працівників. '
          'Додати нового працівника можна.'
    : null;

/// The outlet's people. Managers see the list; only an admin may change it.
class StaffSection extends StatefulWidget {
  const StaffSection({required this.outlet, required this.isAdmin, super.key});

  final Outlet outlet;
  final bool isAdmin;

  @override
  State<StaffSection> createState() => _StaffSectionState();
}

class _StaffSectionState extends State<StaffSection> {
  late Future<List<StaffMember>> _future = _load();

  Future<List<StaffMember>> _load() =>
      context.read<AdminPanelApi>().staff(widget.outlet.id);

  void _reload() => setState(() => _future = _load());

  Future<void> _edit([StaffMember? member]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => RepositoryProvider.value(
        value: context.read<AdminPanelApi>(),
        child: _StaffDialog(outlet: widget.outlet, member: member),
      ),
    );
    if (saved ?? false) _reload();
  }

  Future<void> _delete(StaffMember member) async {
    final api = context.read<AdminPanelApi>();
    final confirmed = await confirmDelete(
      context,
      title: 'Видалити працівника?',
      message: '${member.fullName} (${member.login}) більше не зможе увійти.',
    );
    if (!confirmed || !mounted) return;
    final ok = await runAction(
      context,
      () => api.deleteStaff(widget.outlet.id, member.id),
      success: 'Працівника видалено',
      describe: _describeStaffChange,
    );
    if (ok) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: sectionPaddingOf(context),
      child: PanelCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: AsyncView<List<StaffMember>>(
          future: _future,
          onRetry: _reload,
          builder: (context, staff) {
            final sorted = [...staff]
              ..sort((a, b) => a.role.index.compareTo(b.role.index));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: 'Персонал',
                  count: staff.length,
                  actions: [
                    if (widget.isAdmin)
                      FilledButton.icon(
                        onPressed: _edit,
                        icon: const Icon(
                          Icons.person_add_alt_1_outlined,
                          size: 18,
                        ),
                        label: const Text('Додати'),
                      )
                    else
                      const Tooltip(
                        message: 'Змінювати персонал може лише адміністратор',
                        child: Icon(
                          Icons.lock_outline,
                          size: 18,
                          color: PanelColors.muted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: sorted.isEmpty
                      ? const EmptyState(
                          icon: Icons.badge_outlined,
                          text: 'На точці ще немає працівників',
                        )
                      : PanelTable(
                          columns: const [
                            PanelColumn('Ім’я', flex: 4),
                            PanelColumn('Логін', flex: 3),
                            PanelColumn('Роль', flex: 2),
                          ],
                          rows: [
                            for (final m in sorted)
                              [
                                Row(
                                  children: [
                                    InitialsAvatar(m.fullName, size: 26),
                                    const SizedBox(width: 10),
                                    Flexible(
                                      child: Text(
                                        m.fullName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  m.login,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: PanelColors.muted,
                                  ),
                                ),
                                Pill(m.role.label, color: _roleColor(m)),
                              ],
                          ],
                          trailing: (i) {
                            final m = sorted[i];
                            // Admins come from the seeder; the API cannot
                            // assign or remove that role.
                            final editable =
                                widget.isAdmin && m.role != StaffRole.admin;
                            return RowMenu(
                              onEdit: editable ? () => _edit(m) : null,
                              onDelete: editable ? () => _delete(m) : null,
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Color _roleColor(StaffMember member) => switch (member.role) {
    StaffRole.admin => PanelColors.danger,
    StaffRole.manager => PanelColors.accent,
    StaffRole.cashier => PanelColors.success,
  };
}

class _StaffDialog extends StatefulWidget {
  const _StaffDialog({required this.outlet, this.member});

  final Outlet outlet;
  final StaffMember? member;

  @override
  State<_StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends State<_StaffDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.member?.firstName);
  late final _lastName = TextEditingController(text: widget.member?.lastName);
  late final _login = TextEditingController(text: widget.member?.login);
  final _password = TextEditingController();
  late StaffRole _role = widget.member?.role ?? StaffRole.cashier;
  bool _busy = false;

  bool get _isNew => widget.member == null;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final api = context.read<AdminPanelApi>();
    final member = widget.member;
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => member == null
          ? api.createStaff(
              widget.outlet.id,
              firstName: _firstName.text.trim(),
              lastName: _lastName.text.trim(),
              login: _login.text.trim(),
              role: _role,
              password: _password.text,
            )
          : api.updateStaff(
              widget.outlet.id,
              member.id,
              firstName: _firstName.text.trim(),
              lastName: _lastName.text.trim(),
              login: _login.text.trim(),
              role: _role,
              password: _password.text,
            ),
      success: _isNew ? 'Працівника додано' : 'Зміни збережено',
      describe: _isNew ? null : _describeStaffChange,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  String? _nameRule(String? value) {
    final length = (value ?? '').trim().length;
    return length < 2 || length > 20 ? 'Від 2 до 20 символів' : null;
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: _isNew ? 'Новий працівник' : 'Редагувати працівника',
      formKey: _formKey,
      busy: _busy,
      onSubmit: _submit,
      children: [
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _firstName,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Ім’я'),
                validator: _nameRule,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _lastName,
                decoration: const InputDecoration(labelText: 'Прізвище'),
                validator: _nameRule,
              ),
            ),
          ],
        ),
        TextFormField(
          controller: _login,
          decoration: const InputDecoration(
            labelText: 'Логін',
            helperText: 'Латинські малі літери й цифри, 3–20 символів',
          ),
          validator: (v) => RegExp(r'^[a-z0-9]{3,20}$').hasMatch(v ?? '')
              ? null
              : 'Лише a–z і 0–9, від 3 до 20 символів',
        ),
        SegmentedButton<StaffRole>(
          segments: const [
            ButtonSegment(
              value: StaffRole.cashier,
              label: Text('Касир'),
              icon: Icon(Icons.point_of_sale),
            ),
            ButtonSegment(
              value: StaffRole.manager,
              label: Text('Менеджер'),
              icon: Icon(Icons.manage_accounts_outlined),
            ),
          ],
          selected: {_role},
          onSelectionChanged: (s) => setState(() => _role = s.first),
        ),
        TextFormField(
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(
            labelText: 'Пароль',
            helperText: _isNew
                ? 'Щонайменше 8 символів'
                : 'Залиште порожнім, щоб не змінювати',
          ),
          validator: (v) {
            final value = v ?? '';
            if (!_isNew && value.isEmpty) return null;
            return value.length < 8 ? 'Щонайменше 8 символів' : null;
          },
        ),
      ],
    );
  }
}
