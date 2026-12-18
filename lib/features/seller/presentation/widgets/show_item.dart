import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/core/utils/money.dart';
import 'package:prro/features/seller/presentation/bloc/items_tiles/items_tiles_bloc.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';
import 'package:prro/features/seller/presentation/widgets/catalog_tile_image.dart';
import 'package:prro/features/seller/presentation/widgets/options_picker_dialog.dart';
import 'package:prro/features/seller/presentation/widgets/variant_picker_dialog.dart';

/// One catalog cell, in the till's original card look: a white rounded card
/// with a picture slot on top (photo or icon), the name and the price below.
class ShowItem<T extends Item> extends StatelessWidget {
  factory ShowItem(T item) {
    return ShowItem._(item: item);
  }

  const ShowItem._({required this.item, super.key});
  final T item;

  @override
  Widget build(BuildContext context) {
    final item = this.item;
    return switch (item) {
      Product() => _TileButton(
        label: '${item.name}, ${_price(item)}',
        onTap: () => startAddToCart(context, item),
        child: _TileBody(
          image: CatalogTileImage(
            imageUrl: item.imageUrl,
            fallback: Icons.local_cafe_outlined,
          ),
          name: item.name,
          price: _price(item),
        ),
      ),
      ProductGroup() => _TileButton(
        label: [item.name, ?_lowestPrice(item)].join(', '),
        onTap: () => VariantPickerDialog.show(context, item),
        child: _TileBody(
          image: CatalogTileImage(
            imageUrl: _groupImage(item),
            fallback: Icons.coffee_outlined,
          ),
          name: item.name,
          price: _lowestPrice(item),
        ),
      ),
      Category() => _TileButton(
        label: 'Категорія ${item.name}',
        onTap: () =>
            context.read<ItemsTilesBloc>().add(ItemsTilesEnterCategory(item)),
        child: _TileBody(
          // Categories carry no photo yet; the slot is ready for one.
          image: const CatalogTileImage(
            imageUrl: null,
            fallback: Icons.folder_outlined,
          ),
          name: item.name,
          price: null,
        ),
      ),
    };
  }

  static String _price(Product p) => formatUah(kopecksFromDecimal(p.price));

  /// The cheapest variant's price, or nothing when the group has none.
  static String? _lowestPrice(ProductGroup g) {
    if (g.variants.isEmpty) return null;
    final lowest = g.variants
        .map((v) => kopecksFromDecimal(v.price))
        .reduce((a, b) => a < b ? a : b);
    return formatUah(lowest);
  }

  /// The first variant photo stands in for the group.
  static String? _groupImage(ProductGroup g) {
    for (final v in g.variants) {
      if (v.imageUrl.isNotEmpty) return v.imageUrl;
    }
    return null;
  }
}

/// A tile that is a real button: Tab reaches it, Enter or Space opens it,
/// and focus draws a 2px ring so the keyboard user sees where they are.
class _TileButton extends StatefulWidget {
  const _TileButton({
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_TileButton> createState() => _TileButtonState();
}

class _TileButtonState extends State<_TileButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    // Radius 12 is the Material card the till used before the redesign.
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: _focused
          ? const BorderSide(color: TillColors.primary, width: 2)
          : BorderSide.none,
    );
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: Material(
        color: TillColors.tile,
        shape: shape,
        elevation: 1,
        shadowColor: TillColors.ink.withValues(alpha: 0.3),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onFocusChange: (f) => setState(() => _focused = f),
          hoverColor: TillColors.ink.withValues(alpha: 0.04),
          highlightColor: TillColors.ink.withValues(alpha: 0.08),
          splashColor: TillColors.ink.withValues(alpha: 0.06),
          child: widget.child,
        ),
      ),
    );
  }
}

class _TileBody extends StatelessWidget {
  const _TileBody({
    required this.image,
    required this.name,
    required this.price,
  });

  final Widget image;
  final String name;
  final String? price;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          image,
          const SizedBox(height: 8),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: TillColors.ink,
            ),
          ),
          if (price != null) ...[
            const SizedBox(height: 4),
            Text(
              price!,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: TillColors.inkMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
