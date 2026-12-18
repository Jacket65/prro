import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/models/menu.dart';
import 'package:prro/features/admin/domain/repositories/menu_repository_i.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared pieces of the menu sections.

/// Loads the outlet's menu once and keeps it on screen across reloads, like
/// [AsyncView], but with the tree in the state: the sections edit it in place
/// (reorder, a stop-list tap) before the backend answers.
mixin MenuTreeLoader<W extends StatefulWidget> on State<W> {
  int get outletId;

  MenuTree? tree;
  Object? _error;
  bool _loading = false;

  late final MenuRepositoryI menuRepo = context.read<MenuRepositoryI>();

  @override
  void initState() {
    super.initState();
    unawaited(reload());
  }

  Future<void> reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final next = await menuRepo.fetchMenu(outletId);
      if (!mounted) return;
      setState(() {
        tree = next;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// The loaded tree through [builder], a spinner before the first load and
  /// the error with a retry when nothing is on screen yet.
  Widget treeView(Widget Function(MenuTree tree) builder) {
    final current = tree;
    if (current == null) {
      final error = _error;
      return error != null
          ? ErrorState(error: error, onRetry: reload)
          : const Center(child: CircularProgressIndicator());
    }
    return Stack(
      children: [
        Positioned.fill(child: builder(current)),
        if (_loading)
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(minHeight: 2),
          ),
      ],
    );
  }
}

/// Shows a dialog of the menu sections. The dialog lives on the root
/// navigator, outside the panel, so the repository and the panel's theme are
/// handed over explicitly.
Future<T?> showMenuDialog<T>(BuildContext context, Widget dialog) {
  final repo = context.read<MenuRepositoryI>();
  final theme = Theme.of(context);
  return showDialog<T>(
    context: context,
    builder: (_) => RepositoryProvider.value(
      value: repo,
      child: Theme(data: theme, child: dialog),
    ),
  );
}

/// The text fields of one translatable value: a controller per language.
class LocalizedControllers {
  LocalizedControllers([LocalizedText initial = const LocalizedText()])
    : _controllers = {
        for (final locale in MenuLocale.values)
          locale: TextEditingController(text: initial.of(locale)),
      };

  final Map<MenuLocale, TextEditingController> _controllers;

  TextEditingController operator [](MenuLocale locale) => _controllers[locale]!;

  LocalizedText get value {
    var text = const LocalizedText();
    for (final MapEntry(:key, :value) in _controllers.entries) {
      text = text.withValue(key, value.text);
    }
    return text;
  }

  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
  }
}

/// UA / EN / RU in one row. A language switched off for the public menu keeps
/// its tab, so it can be filled in advance, but is marked.
class LocaleSwitch extends StatelessWidget {
  const LocaleSwitch({
    required this.selected,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final MenuLocale selected;
  final Set<MenuLocale> enabled;
  final ValueChanged<MenuLocale> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<MenuLocale>(
      showSelectedIcon: false,
      segments: [
        for (final locale in MenuLocale.values)
          ButtonSegment(
            value: locale,
            tooltip: enabled.contains(locale)
                ? locale.label
                : '${locale.label}: вимкнено в меню',
            label: Text(
              enabled.contains(locale) ? locale.short : '${locale.short} ·',
            ),
          ),
      ],
      selected: {selected},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

/// A photo from the backend: a network URL, or a `data:` URL (the mock).
class MenuImage extends StatelessWidget {
  const MenuImage(this.url, {this.size = 44, this.width, super.key});

  final String? url;
  final double size;

  /// Defaults to [size] (a square).
  final double? width;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final placeholder = Container(
      width: width ?? size,
      height: size,
      color: PanelColors.canvas,
      child: Icon(
        Icons.image_outlined,
        size: size * 0.45,
        color: PanelColors.border,
      ),
    );
    Widget image;
    if (url == null) {
      image = placeholder;
    } else if (url.startsWith('data:')) {
      image = Image.memory(
        UriData.parse(url).contentAsBytes(),
        width: width ?? size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    } else {
      image = Image.network(
        url,
        width: width ?? size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(8), child: image);
  }
}

/// Lets the user pick one image. `null` when cancelled; throws a readable
/// error when the file is over [maxBytes].
Future<MenuUpload?> pickMenuImage({int maxBytes = 10 * 1024 * 1024}) async {
  final file = await FilePicker.pickFile(type: FileType.image);
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > maxBytes) {
    throw StateError(
      'Файл завеликий: ${(bytes.length / 1024 / 1024).toStringAsFixed(1)} МБ, '
      'можна до ${maxBytes ~/ 1024 ~/ 1024} МБ',
    );
  }
  return MenuUpload(fileName: file.name, bytes: bytes);
}

/// Opens the public menu in the browser.
Future<void> openPublicMenu(BuildContext context, String? url) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = url == null ? null : Uri.tryParse(url);
  final opened =
      uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Не вдалося відкрити меню')),
    );
  }
}

/// A button to the public menu, for section headers.
class OpenMenuButton extends StatelessWidget {
  const OpenMenuButton(this.url, {super.key});

  final String? url;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: url == null ? null : () => openPublicMenu(context, url),
      icon: const Icon(Icons.open_in_new, size: 18),
      label: const Text('Відкрити меню'),
    );
  }
}

/// "65 / 75 ₴": the variants' prices in menu order, one currency sign.
String menuPrices(MenuProduct product) {
  if (product.variants.isEmpty) return 'без ціни';
  final prices = product.variants.map((v) {
    final text = v.price.toStringAsFixed(2);
    return text.endsWith('.00') ? text.substring(0, text.length - 3) : text;
  });
  return '${prices.join(' / ')} ₴';
}

/// "В наявності" / "1 з 2" / "Стоп-лист", short enough for a pill.
({String label, Color color}) menuAvailability(MenuProduct product) {
  final available = product.availableCount;
  final total = product.variants.length;
  if (total == 0) return (label: 'Без варіантів', color: PanelColors.muted);
  if (available == 0) return (label: 'Стоп-лист', color: PanelColors.danger);
  if (available == total) {
    return (label: 'В наявності', color: PanelColors.success);
  }
  return (label: '$available з $total', color: PanelColors.warning);
}

const _translit = {
  'а': 'a',
  'б': 'b',
  'в': 'v',
  'г': 'h',
  'ґ': 'g',
  'д': 'd',
  'е': 'e',
  'є': 'ie',
  'ж': 'zh',
  'з': 'z',
  'и': 'y',
  'і': 'i',
  'ї': 'i',
  'й': 'i',
  'к': 'k',
  'л': 'l',
  'м': 'm',
  'н': 'n',
  'о': 'o',
  'п': 'p',
  'р': 'r',
  'с': 's',
  'т': 't',
  'у': 'u',
  'ф': 'f',
  'х': 'kh',
  'ц': 'ts',
  'ч': 'ch',
  'ш': 'sh',
  'щ': 'shch',
  'ь': '',
  'ю': 'iu',
  'я': 'ia',
  'ё': 'e',
  'ы': 'y',
  'э': 'e',
  'ъ': '',
  '’': '',
  "'": '',
};

/// A URL-safe slug: Ukrainian transliterated (the official romanization,
/// simplified), anything else non-alphanumeric turned into single dashes.
String slugify(String text) {
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    buffer.write(_translit[char] ?? char);
  }
  return buffer
      .toString()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

final slugPattern = RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$');

String? validateSlug(String? value) {
  final slug = (value ?? '').trim();
  if (slug.isEmpty) return 'Обов’язкове поле';
  if (slug.length > 80) return 'Не довше за 80 символів';
  if (!slugPattern.hasMatch(slug)) {
    return 'Лише латиниця, цифри й дефіс між ними';
  }
  return null;
}

/// The drag handle of a reorderable row, which also moves the row from the
/// keyboard: Tab to it, then Alt+↑ / Alt+↓. Screen readers get the same two
/// moves as custom actions. [onMove] takes the row's final index, as
/// `ReorderableListView.onReorderItem` does.
class ReorderHandle extends StatefulWidget {
  const ReorderHandle({
    required this.index,
    required this.count,
    required this.label,
    required this.onMove,
    super.key,
  });

  final int index;
  final int count;

  /// What the row is, for the handle's accessible name.
  final String label;
  final void Function(int from, int to) onMove;

  @override
  State<ReorderHandle> createState() => _ReorderHandleState();
}

class _MoveIntent extends Intent {
  const _MoveIntent(this.delta);

  final int delta;
}

class _ReorderHandleState extends State<ReorderHandle> {
  bool _focused = false;

  void _move(int delta) {
    final to = widget.index + delta;
    if (to < 0 || to >= widget.count) return;
    widget.onMove(widget.index, to);
  }

  @override
  Widget build(BuildContext context) {
    final canUp = widget.index > 0;
    final canDown = widget.index < widget.count - 1;
    return Semantics(
      label: 'Порядок: ${widget.label}',
      customSemanticsActions: {
        if (canUp) const CustomSemanticsAction(label: 'Вгору'): () => _move(-1),
        if (canDown) const CustomSemanticsAction(label: 'Вниз'): () => _move(1),
      },
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.grab,
        onShowFocusHighlight: (on) => setState(() => _focused = on),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): _MoveIntent(
            -1,
          ),
          SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): _MoveIntent(
            1,
          ),
        },
        actions: {
          _MoveIntent: CallbackAction<_MoveIntent>(
            onInvoke: (intent) => _move(intent.delta),
          ),
        },
        child: Tooltip(
          message: 'Перетягніть або Alt+↑ / Alt+↓',
          waitDuration: const Duration(milliseconds: 600),
          child: ReorderableDragStartListener(
            index: widget.index,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _focused ? PanelColors.accent : Colors.transparent,
                  width: 2,
                ),
              ),
              child: const Icon(Icons.drag_indicator, color: PanelColors.muted),
            ),
          ),
        ),
      ),
    );
  }
}
