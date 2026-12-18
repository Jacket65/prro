import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/seller/presentation/bloc/items_tiles/items_tiles_bloc.dart';
import 'package:prro/features/seller/presentation/bloc/search/catalog_search_cubit.dart';
import 'package:prro/features/seller/presentation/theme/till_theme.dart';
import 'package:prro/features/seller/presentation/widgets/product_tiles.dart';

/// The catalog side of the till: a breadcrumb line and the tile grid. An
/// active search replaces the catalog until it is cleared.
class ItemsTiles extends StatelessWidget {
  const ItemsTiles({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: TillColors.canvas,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: BlocBuilder<CatalogSearchCubit, CatalogSearchState>(
          builder: (context, search) => switch (search) {
            CatalogSearchIdle() => const _CatalogView(),
            CatalogSearchLoading() => const _Section(
              title: _Crumb(text: 'Пошук'),
              child: Center(child: CircularProgressIndicator()),
            ),
            CatalogSearchError(:final message) => _Section(
              title: const _Crumb(text: 'Пошук'),
              child: _Message(icon: Icons.error_outline, text: message),
            ),
            CatalogSearchResults(:final items) when items.isEmpty =>
              const _Section(
                title: _Crumb(text: 'Пошук'),
                child: _Message(
                  icon: Icons.search_off,
                  text: 'Нічого не знайдено. Спробуйте іншу назву.',
                ),
              ),
            CatalogSearchResults(:final items) => _Section(
              title: _Crumb(text: 'Знайдено: ${items.length}'),
              child: ProductTiles(items: items),
            ),
          },
        ),
      ),
    );
  }
}

class _CatalogView extends StatelessWidget {
  const _CatalogView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ItemsTilesBloc, ItemsTilesState>(
      builder: (context, state) {
        final category = switch (state) {
          ItemsTilesLoaded(:final category) => category,
          _ => null,
        };
        final title = category == null
            ? const _Crumb(text: 'Категорії')
            : _Breadcrumb(name: category.name);
        return _Section(
          title: title,
          child: switch (state) {
            ItemsTilesLoading() => const Center(
              child: CircularProgressIndicator(),
            ),
            ItemsTilesError(:final message) => _Message(
              icon: Icons.error_outline,
              text: message,
              action: FilledButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Спробувати ще раз'),
                onPressed: () => context.read<ItemsTilesBloc>().add(
                  const ItemsTilesStarted(),
                ),
              ),
            ),
            ItemsTilesLoaded(:final items) when items.isEmpty => _Message(
              icon: Icons.inventory_2_outlined,
              text: category == null
                  ? 'У меню ще немає категорій. Їх додають в адмінці.'
                  : 'У цій категорії поки немає товарів.',
            ),
            ItemsTilesLoaded(:final items) => ProductTiles(items: items),
          },
        );
      },
    );
  }
}

/// A title line over the grid, then the grid filling the rest.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final Widget title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 48, child: title),
        Expanded(child: child),
      ],
    );
  }
}

class _Crumb extends StatelessWidget {
  const _Crumb({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: TillColors.ink,
          ),
        ),
      ),
    );
  }
}

/// «Категорії › Кава»: the first part leads back to the top level.
class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        TextButton.icon(
          onPressed: () =>
              context.read<ItemsTilesBloc>().add(const ItemsTilesBack()),
          icon: const Icon(Icons.arrow_back, size: 20),
          label: const Text('Категорії'),
          style: TextButton.styleFrom(
            foregroundColor: TillColors.inkMuted,
            textStyle: const TextStyle(fontSize: 18),
          ),
        ),
        const Text(
          '›',
          style: TextStyle(fontSize: 20, color: TillColors.inkMuted),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: TillColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: TillColors.inkMuted),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: TillColors.inkMuted),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
