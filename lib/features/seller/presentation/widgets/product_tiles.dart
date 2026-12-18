import 'package:material_ui/material_ui.dart';
import 'package:prro/core/domain/catalog_item.dart';
import 'package:prro/features/seller/presentation/widgets/show_item.dart';

/// The catalog grid: square cards up to 250px, as the till had them before
/// the redesign. Going back lives in the breadcrumb above it, so every cell
/// here is something to open or to sell.
class ProductTiles extends StatelessWidget {
  const ProductTiles({required this.items, super.key});
  final List<Item> items;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 250,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) => ShowItem(items[index]),
    );
  }
}
