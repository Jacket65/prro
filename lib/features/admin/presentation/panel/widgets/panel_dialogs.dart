import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';

/// Runs a backend action and reports the outcome in a snackbar. Returns
/// whether it succeeded, so the caller knows to reload its data. [describe]
/// replaces the default error text for failures the caller can explain
/// better than the server does.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
  String? Function(Object error)? describe,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    if (success != null) {
      messenger.showSnackBar(SnackBar(content: Text(success)));
    }
    return true;
  } on Object catch (e) {
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: PanelColors.danger,
        content: Text(describe?.call(e) ?? 'Помилка: $e'),
      ),
    );
    return false;
  }
}

Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.delete_outline, color: PanelColors.danger),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Скасувати'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: PanelColors.danger),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Видалити'),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Asks for one name. Returns the trimmed text, or `null` when cancelled.
Future<String?> askName(
  BuildContext context, {
  required String title,
  String label = 'Назва',
  String initial = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(title: title, label: label, initial: initial),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.label,
    required this.initial,
  });

  final String title;
  final String label;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: widget.title,
      formKey: _formKey,
      onSubmit: _submit,
      children: [
        TextFormField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(labelText: widget.label),
          validator: (v) =>
              (v ?? '').trim().length < 2 ? 'Щонайменше 2 символи' : null,
          onFieldSubmitted: (_) => _submit(),
        ),
      ],
    );
  }
}

/// The shell every panel form uses: a title, a scrollable column of fields,
/// and Cancel / Save buttons.
class FormDialog extends StatelessWidget {
  const FormDialog({
    required this.title,
    required this.children,
    required this.onSubmit,
    this.formKey,
    this.submitLabel = 'Зберегти',
    this.width = 440,
    this.busy = false,
    super.key,
  });

  final String title;
  final List<Widget> children;

  /// `null` disables the submit button: there is nothing (valid) to send.
  final VoidCallback? onSubmit;
  final GlobalKey<FormState>? formKey;
  final String submitLabel;
  final double width;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: width,
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final child in children) ...[
                  child,
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Скасувати'),
        ),
        FilledButton(
          onPressed: busy || onSubmit == null ? null : onSubmit,
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(submitLabel),
        ),
      ],
    );
  }
}
