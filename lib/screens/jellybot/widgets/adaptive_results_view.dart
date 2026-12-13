import 'package:material_ui/material_ui.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/screens/jellybot/widgets/search_result_card.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';

class AdaptiveResultsView extends StatelessWidget {
  final List<ProviderSearchItemDto> items;
  final IProvider? provider;

  /// Per-item provider ("Tous les fournisseurs"), same order as [items]; replaces [provider].
  final List<IProvider?>? itemProviders;
  final void Function(ProviderSearchItemDto) onAdd;

  /// Inset from the page edges; 0 where the page already pads its content (Ajouter).
  final double horizontalPadding;

  const AdaptiveResultsView({
    super.key,
    required this.items,
    required this.provider,
    this.itemProviders,
    required this.onAdd,
    this.horizontalPadding = 16,
  });

  int _crossAxisCountFor(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (AdaptiveLayout.layoutModeOf(context) == LayoutMode.single) return 1;
    if (width >= 1400) return 3;
    if (width >= 900) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final crossAxisCount = _crossAxisCountFor(context);

    if (crossAxisCount == 1) {
      return SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => SearchResultCard(
              item: items[index],
              provider: itemProviders == null ? provider : itemProviders![index],
              onAdd: () => onAdd(items[index]),
            ),
            childCount: items.length,
          ),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisExtent: 160,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) => SearchResultCard(
            item: items[index],
            provider: itemProviders == null ? provider : itemProviders![index],
            onAdd: () => onAdd(items[index]),
          ),
          childCount: items.length,
        ),
      ),
    );
  }
}
