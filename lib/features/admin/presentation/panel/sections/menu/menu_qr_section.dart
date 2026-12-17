import 'dart:convert';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_widgets.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// The QR code for the tables: the public menu's address with `?src=qr`, so
/// visits from a table can be told apart (the page's canonical URL drops
/// the query). Downloads as SVG for print and as a 2400 px PNG.
class MenuQrSection extends StatefulWidget {
  const MenuQrSection({required this.outlet, super.key});

  final Outlet outlet;

  @override
  State<MenuQrSection> createState() => _MenuQrSectionState();
}

class _MenuQrSectionState extends State<MenuQrSection> with MenuTreeLoader {
  @override
  int get outletId => widget.outlet.id;

  /// Quartile: a quarter of the code may be smudged or covered and it still
  /// reads, which matters on a table.
  static const int _level = QrErrorCorrectLevel.Q;

  /// The blank margin around the code, in modules (the standard asks for 4).
  static const _quiet = 4;

  static String qrUrl(String publicUrl) {
    final uri = Uri.parse(publicUrl);
    return uri
        .replace(queryParameters: {...uri.queryParameters, 'src': 'qr'})
        .toString();
  }

  /// The code as an SVG: one path, horizontal runs of dark modules merged.
  static String svgOf(String data) {
    final image = QrImage(
      QrCode.fromData(data: data, errorCorrectLevel: _level),
    );
    final n = image.moduleCount;
    final path = StringBuffer();
    for (var row = 0; row < n; row++) {
      var col = 0;
      while (col < n) {
        if (!image.isDark(row, col)) {
          col++;
          continue;
        }
        final start = col;
        while (col < n && image.isDark(row, col)) {
          col++;
        }
        final x = start + _quiet;
        path.write('M$x ${row + _quiet}h${col - start}v1H${x}z');
      }
    }
    final size = n + 2 * _quiet;
    return [
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $size $size"',
      ' shape-rendering="crispEdges">',
      '<rect width="$size" height="$size" fill="#fff"/>',
      '<path d="$path" fill="#000"/>',
      '</svg>',
    ].join();
  }

  /// The code as a square PNG of [size] px, quiet zone included.
  static Future<Uint8List> pngOf(String data, {double size = 2400}) async {
    final qr = QrCode.fromData(data: data, errorCorrectLevel: _level);
    final modules = qr.moduleCount + 2 * _quiet;
    final margin = size * _quiet / modules;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(
        Rect.fromLTWH(0, 0, size, size),
        Paint()..color = const Color(0xFFFFFFFF),
      )
      ..translate(margin, margin);
    QrPainter.withQr(
      qr: qr,
      gapless: true,
    ).paint(canvas, Size.square(size - 2 * margin));
    final image = await recorder.endRecording().toImage(
      size.toInt(),
      size.toInt(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  Future<void> _save(String data, String slug, {required bool svg}) async {
    await runAction(context, () async {
      final bytes = svg
          ? Uint8List.fromList(utf8.encode(svgOf(data)))
          : await pngOf(data);
      await FilePicker.saveFile(
        fileName: 'menu-$slug-qr.${svg ? 'svg' : 'png'}',
        bytes: bytes,
        mimeType: svg ? 'image/svg+xml' : 'image/png',
      );
    });
  }

  Future<void> _copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Посилання скопійовано')));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: sectionPaddingOf(context),
      child: treeView((tree) {
        final publicUrl = tree.venue.publicUrl;
        if (publicUrl == null) {
          return const PanelCard(
            child: EmptyState(
              icon: Icons.qr_code_2,
              text:
                  'Бекенд не повернув адресу меню. Перевірте «Заклад» '
                  '(адреса меню) і налаштування домену.',
            ),
          );
        }
        final data = qrUrl(publicUrl);
        final slug = tree.venue.slug.isEmpty ? 'menu' : tree.venue.slug;
        return SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: PanelCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(12),
                      child: QrImageView(
                        data: data,
                        errorCorrectionLevel: _level,
                        size: 280,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SelectableText(
                      data,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: PanelColors.muted),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _save(data, slug, svg: true),
                          icon: const Icon(Icons.download, size: 18),
                          label: const Text('SVG для друку'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => _save(data, slug, svg: false),
                          icon: const Icon(Icons.image_outlined, size: 18),
                          label: const Text('PNG 2400 px'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _copy(publicUrl),
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text('Скопіювати посилання'),
                        ),
                        OpenMenuButton(publicUrl),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
