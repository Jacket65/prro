import 'package:material_ui/material_ui.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';

/// The picture slot of a catalog tile: the item's photo when it has one,
/// otherwise [fallback] as a grey icon. Every tile kind goes through it, so a
/// photo added to a category or a group later needs only a URL here.
class CatalogTileImage extends StatelessWidget {
  const CatalogTileImage({
    required this.imageUrl,
    required this.fallback,
    this.fallbackSize = 36,
    super.key,
  });

  /// Empty or null means no photo.
  final String? imageUrl;
  final IconData fallback;
  final double fallbackSize;

  static const double width = 120;
  static const double height = 80;

  @override
  Widget build(BuildContext context) {
    final icon = Center(
      child: Icon(fallback, size: fallbackSize, color: TillColors.inkMuted),
    );
    final url = imageUrl;
    return SizedBox(
      width: width,
      height: height,
      child: url == null || url.isEmpty
          ? icon
          : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => icon,
              ),
            ),
    );
  }
}
