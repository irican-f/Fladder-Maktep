import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';
import 'package:sliver_tools/sliver_tools.dart';

import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/boxset_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/folder_model.dart';
import 'package:fladder/models/items/photos_model.dart';
import 'package:fladder/models/items/playlist_model.dart';
import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/shared/media/poster_list_item.dart';
import 'package:fladder/screens/shared/media/poster_widget.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/books/book_tiles.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/item_base_model/item_base_model_extensions.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/map_bool_helper.dart';
import 'package:fladder/util/refresh_state.dart';
import 'package:fladder/util/string_extensions.dart';
import 'package:fladder/util/theme_extensions.dart';
import 'package:fladder/widgets/shared/ensure_visible.dart';
import 'package:fladder/widgets/shared/grid_focus_traveler.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

final libraryViewTypeProvider = StateProvider<LibraryViewTypes>((ref) {
  return LibraryViewTypes.grid;
});

enum LibraryViewTypes {
  grid(icon: IconsaxPlusLinear.grid_2),
  list(icon: IconsaxPlusLinear.grid_6),
  masonry(icon: IconsaxPlusLinear.grid_3);

  const LibraryViewTypes({required this.icon});

  String label(BuildContext context) => switch (this) {
        LibraryViewTypes.grid => context.localized.grid,
        LibraryViewTypes.list => context.localized.list,
        LibraryViewTypes.masonry => context.localized.masonry,
      };

  final IconData icon;
}

class LibraryViews extends ConsumerWidget {
  final List<ItemBaseModel> items;
  final GroupBy groupByType;
  final Function(ItemBaseModel)? onPressed;
  final Set<ItemActions> excludeActions = const {ItemActions.openParent};

  /// Lines under a poster of the grid.
  static const _posterLines = 2;

  const LibraryViews({required this.items, required this.groupByType, this.onPressed, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      sliver: SliverAnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: _getWidget(context, ref),
      ),
    );
  }

  Widget _getWidget(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(librarySearchProvider(key!).select((value) => value.selectedPosters));
    final selectedSet = selected.isEmpty ? const <ItemBaseModel>{} : selected.toSet();
    final posterSizeMultiplier = ref.watch(clientSettingsProvider.select((value) => value.posterSize));
    final libraryProvider = ref.read(librarySearchProvider(key!).notifier);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final posterSize = screenWidth / (AdaptiveLayout.poster(context).gridRatio * posterSizeMultiplier);
    final decimal = posterSize - posterSize.toInt();

    final sortingOptions = ref.watch(librarySearchProvider(key!).select((value) => value.filters.sortingOption));
    final firstFolder = ref.watch(
      librarySearchProvider(key!).select((value) => value.folderOverwrite.included.firstOrNull),
    );
    final isBoxSet = firstFolder is BoxSetModel;
    final isPlaylist = firstFolder is PlaylistModel;

    List<ItemAction> otherActions(ItemBaseModel item) {
      if (!isBoxSet && !isPlaylist) return const [];
      return [
        if (isBoxSet) ...{
          ItemActionButton(
            label: Text(context.localized.removeFromCollection),
            icon: const Icon(IconsaxPlusLinear.archive_slash),
            action: () async {
              await libraryProvider.removeFromCollection(items: [item]);
              if (context.mounted) {
                context.refreshData();
              }
            },
          )
        },
        if (isPlaylist) ...{
          ItemActionButton(
            label: Text(context.localized.removeFromPlaylist),
            icon: const Icon(IconsaxPlusLinear.archive_minus),
            action: () async {
              await libraryProvider.removeFromPlaylist(items: [item]);
              if (context.mounted) {
                context.refreshData();
              }
            },
          )
        }
      ];
    }

    final inBooksLibrary = ref.watch(librarySearchProvider(key!).select((value) => value.isBooksLibrary));
    final books = isBookList(items, inBooksLibrary: inBooksLibrary);

    switch (ref.watch(libraryViewTypeProvider)) {
      case LibraryViewTypes.grid:
        Widget createGrid(List<ItemBaseModel> items) {
          final width = screenWidth;
          final cellWidth = (width / posterSize).floorToDouble();
          final crossAxisCount = ((width / cellWidth).floor()).clamp(2, 10);
          return GridFocusTraveler(
            itemCount: items.length,
            crossAxisCount: crossAxisCount,
            gridDelegate: books
                ? BookGridDelegate(
                    crossAxisCount: crossAxisCount,
                    spacing: 8,
                    textHeight: posterTextHeight(context, _posterLines),
                  )
                : SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: items.getMostCommonType.aspectRatio,
                  ),
            itemBuilder: (other, selectedIndex, index) {
              final item = items[index];
              return PosterWidget(
                key: Key(item.id),
                poster: item,
                maxLines: _posterLines,
                subTitle: item.subTitle(sortingOptions),
                excludeActions: excludeActions,
                otherActions: otherActions(item),
                selected: selectedSet.contains(item),
                onUserDataChanged: (id, newData) => libraryProvider.updateUserData(id, newData),
                onItemRemoved: (oldItem) => libraryProvider.removeFromPosters([oldItem.id]),
                onItemUpdated: (newItem) => libraryProvider.updateItem(newItem),
                onPressed: (action, item) async => onItemPressed(action, key, item, ref, context),
                onFocusChanged: (focus) {
                  if (focus) {
                    other.ensureVisible();
                  }
                },
              );
            },
          );
        }

        if (groupByType != GroupBy.none) {
          final groupedItems = groupItemsBy(context, items, groupByType);
          return MultiSliver(
              children: groupedItems.entries.map(
            (element) {
              final name = element.key;
              final group = element.value;
              return stickyHeaderBuilder(
                context,
                header: name,
                sliver: createGrid(group),
              );
            },
          ).toList());
        } else {
          return SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            sliver: createGrid(items),
          );
        }
      case LibraryViewTypes.list:
        Widget listBuilder(List<ItemBaseModel> items) {
          return SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final poster = items[index];
              return FocusProvider(
                autoFocus: index == 0,
                child: PosterListItem(
                  poster: poster,
                  selected: selectedSet.contains(poster),
                  excludeActions: excludeActions,
                  otherActions: otherActions(poster),
                  subTitle: poster.subTitle(sortingOptions),
                  onUserDataChanged: (id, newData) => libraryProvider.updateUserData(id, newData),
                  onItemRemoved: (oldItem) => libraryProvider.removeFromPosters([oldItem.id]),
                  onItemUpdated: (newItem) => libraryProvider.updateItem(newItem),
                  onPressed: (action, item) async => onItemPressed(action, key, item, ref, context),
                ),
              );
            },
          );
        }
        if (groupByType != GroupBy.none) {
          final groupedItems = groupItemsBy(context, items, groupByType);
          return MultiSliver(
              children: groupedItems.entries.map(
            (element) {
              final name = element.key;
              final group = element.value;
              return stickyHeaderBuilder(
                context,
                header: name,
                sliver: listBuilder(group),
              );
            },
          ).toList());
        }
        return listBuilder(items);
      case LibraryViewTypes.masonry:
        if (groupByType != GroupBy.none) {
          final groupedItems = groupItemsBy(context, items, groupByType);
          return MultiSliver(
              children: groupedItems.entries.map(
            (element) {
              final name = element.key;
              final group = element.value;
              return stickyHeaderBuilder(
                context,
                header: name,
                //MasonryGridView because SliverMasonryGrid breaks scrolling
                sliver: SliverToBoxAdapter(
                  child: MasonryGridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: (8 * decimal) + 8,
                    crossAxisSpacing: (8 * decimal) + 8,
                    gridDelegate: SliverSimpleGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent:
                          (MediaQuery.sizeOf(context).width ~/ (lerpDouble(250, 75, posterSizeMultiplier) ?? 1.0))
                                  .toDouble() *
                              12,
                    ),
                    itemCount: group.length,
                    itemBuilder: (context, index) {
                      final item = group[index];
                      return PosterWidget(
                        key: Key(item.id),
                        poster: item,
                        aspectRatio: item.primaryRatio ?? (books ? bookCoverRatio : null),
                        selected: selectedSet.contains(item),
                        inlineTitle: true,
                        subTitle: item.subTitle(sortingOptions),
                        excludeActions: excludeActions,
                        otherActions: otherActions(group[index]),
                        onUserDataChanged: (id, newData) => libraryProvider.updateUserData(id, newData),
                        onItemRemoved: (oldItem) => libraryProvider.removeFromPosters([oldItem.id]),
                        onItemUpdated: (newItem) => libraryProvider.updateItem(newItem),
                        onPressed: (action, item) async => onItemPressed(action, key, item, ref, context),
                      );
                    },
                  ),
                ),
              );
            },
          ).toList());
        } else {
          return SliverMasonryGrid.count(
            mainAxisSpacing: (8 * decimal) + 8,
            crossAxisSpacing: (8 * decimal) + 8,
            crossAxisCount: posterSize.clamp(2, double.maxFinite).toInt(),
            childCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return PosterWidget(
                poster: item,
                key: Key(item.id),
                aspectRatio: item.primaryRatio ?? (books ? bookCoverRatio : null),
                selected: selectedSet.contains(item),
                inlineTitle: true,
                excludeActions: excludeActions,
                otherActions: otherActions(item),
                subTitle: item.subTitle(sortingOptions),
                onUserDataChanged: (id, newData) => libraryProvider.updateUserData(id, newData),
                onItemRemoved: (oldItem) => libraryProvider.removeFromPosters([oldItem.id]),
                onItemUpdated: (newItem) => libraryProvider.updateItem(newItem),
                onPressed: (action, item) async => onItemPressed(action, key, item, ref, context),
              );
            },
          );
        }
    }
  }

  SliverStickyHeader stickyHeaderBuilder(
    BuildContext context, {
    required String header,
    Widget? sliver,
  }) {
    return SliverStickyHeader(
      header: Container(
        height: 50,
        alignment: Alignment.centerLeft,
        child: Transform.translate(
          offset: const Offset(-20, 0),
          child: Container(
            decoration: BoxDecoration(
              color: context.colors.surface.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                header,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
      sliver: sliver,
    );
  }

  Map<String, List<ItemBaseModel>> groupItemsBy(BuildContext context, List<ItemBaseModel> list, GroupBy groupOption) {
    switch (groupOption) {
      case GroupBy.dateAdded:
        final formatter = DateFormat.yMMMMd(context.localized.localeName);
        final formattedDays = <int, String>{};
        return groupBy(items, (poster) {
          final d = poster.overview.dateAdded!;
          final dayKey = (d.year << 9) | (d.month << 5) | d.day;
          return formattedDays[dayKey] ??= formatter.format(DateTime(d.year, d.month, d.day));
        });
      case GroupBy.releaseDate:
        final unknown = context.localized.unknown;
        return groupBy(list, (poster) => poster.overview.yearAired?.toString() ?? unknown);
      case GroupBy.rating:
        final noRating = context.localized.noRating;
        return groupBy(list, (poster) => poster.overview.parentalRating ?? noRating);
      case GroupBy.tags:
        return groupByList(context, list, true);
      case GroupBy.genres:
        return groupByList(context, list, false);
      case GroupBy.name:
        return groupBy(list, (poster) => poster.name[0].capitalize());
      case GroupBy.type:
        return groupBy(list, (poster) => _typeLabel(context, poster));
      case GroupBy.none:
        return {};
    }
  }

  Future<void> onItemPressed(
    Function() action,
    Key? key,
    ItemBaseModel item,
    WidgetRef ref,
    BuildContext context,
  ) async {
    final selectMode = ref.read(librarySearchProvider(key!).select((value) => value.selecteMode));
    if (selectMode) {
      ref.read(librarySearchProvider(key).notifier).toggleSelection(item);
      return;
    }
    switch (item) {
      case PhotoModel _:
        final photoList = items.whereType<PhotoModel>().toList();
        if (context.mounted) {
          await context.router.push(PhotoViewerRoute(
            items: photoList,
            photoQueueSource: ref.read(librarySearchProvider(key).notifier).createPhotoQueueSource(shuffle: false),
            selected: item.id,
          ));
        }
        if (context.mounted) context.refreshData();
        break;
      default:
        action.call();
        break;
    }
  }
}

/// "Manga" for a book or a series folder whose type is known, else "Livre", "Film"…
String _typeLabel(BuildContext context, ItemBaseModel item) {
  final bookType = item is BookModel || item is FolderModel ? BookType.fromTags(item.overview.tags) : null;
  return bookType?.label(context.localized) ?? item.type.label(context.localized);
}

Map<String, List<ItemBaseModel>> groupByList(BuildContext context, List<ItemBaseModel> items, bool tags) {
  List<String> groupLabels(ItemBaseModel item) =>
      tags ? item.overview.tags.whereNot(ChapterRanges.isRangeTag).toList() : item.overview.genres;

  final Map<String, int> tagsCount = {};
  for (var i = 0; i < items.length; i++) {
    final list = groupLabels(items[i]);
    for (var j = 0; j < list.length; j++) {
      final tag = list[j];
      tagsCount[tag] = (tagsCount[tag] ?? 0) + 1;
    }
  }

  final List<String> sortedTags = tagsCount.keys.toList()..sort((a, b) => tagsCount[a]!.compareTo(tagsCount[b]!));
  final Map<String, int> tagRank = {for (var i = 0; i < sortedTags.length; i++) sortedTags[i]: i};

  final Map<String, List<ItemBaseModel>> groupedItems = {};
  String? noneLabel;

  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    final itemTags = groupLabels(item);
    final String key;
    if (itemTags.isEmpty) {
      key = noneLabel ??= context.localized.none;
    } else if (itemTags.length == 1) {
      key = itemTags[0];
    } else {
      var best1 = itemTags[0];
      var rank1 = tagRank[best1] ?? 0x7fffffff;
      var best2 = itemTags[1];
      var rank2 = tagRank[best2] ?? 0x7fffffff;
      if (rank2 < rank1) {
        final tmpT = best1;
        best1 = best2;
        best2 = tmpT;
        final tmpR = rank1;
        rank1 = rank2;
        rank2 = tmpR;
      }
      for (var j = 2; j < itemTags.length; j++) {
        final t = itemTags[j];
        final r = tagRank[t] ?? 0x7fffffff;
        if (r < rank1) {
          best2 = best1;
          rank2 = rank1;
          best1 = t;
          rank1 = r;
        } else if (r < rank2) {
          best2 = t;
          rank2 = r;
        }
      }
      key = '$best1, $best2';
    }
    (groupedItems[key] ??= <ItemBaseModel>[]).add(item);
  }

  return groupedItems;
}
