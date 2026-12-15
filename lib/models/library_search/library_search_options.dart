import 'package:material_ui/material_ui.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/util/localization_helper.dart';

enum SortingOptions {
  sortName([ItemSortBy.sortname, ItemSortBy.name]),
  communityRating([ItemSortBy.communityrating]),
  criticRating([ItemSortBy.criticrating]),
  parentalRating([ItemSortBy.officialrating]),
  dateAdded([ItemSortBy.datecreated]),
  dateLastContentAdded([ItemSortBy.datelastcontentadded]),
  favorite([ItemSortBy.isfavoriteorliked]),
  datePlayed([ItemSortBy.dateplayed]),
  folders([ItemSortBy.isfolder]),
  playCount([ItemSortBy.playcount]),
  releaseDate([ItemSortBy.productionyear, ItemSortBy.premieredate]),
  runTime([ItemSortBy.runtime]),
  random([ItemSortBy.random]),

  /// My JellyMaktep score: no server sort, the library search loads rated titles itself (single libraries only).
  myScore([]);

  const SortingOptions(this.value);
  final List<ItemSortBy> value;

  List<ItemSortBy> get toSortBy => [...value, ItemSortBy.sortname, ItemSortBy.name];

  String label(BuildContext context) => switch (this) {
    sortName => context.localized.name,
    communityRating => context.localized.communityRating,
    criticRating => context.localized.criticRating,
    parentalRating => context.localized.parentalRating,
    dateAdded => context.localized.dateAdded,
    dateLastContentAdded => context.localized.dateLastContentAdded,
    favorite => context.localized.favorite,
    datePlayed => context.localized.datePlayed,
    folders => context.localized.sortFoldersFirst,
    playCount => context.localized.playCount,
    releaseDate => context.localized.releaseDate,
    runTime => context.localized.runTime,
    random => context.localized.random,
    myScore => context.localized.sortMyScore,
  };
}

/// The sort search opens with: the caller's when it asked for one (a missing half as name / ascending, as before),
/// else the user's default from Settings.
(SortingOptions, SortingOrder) startSort({
  SortingOptions? option,
  SortingOrder? order,
  required SortingOptions defaultOption,
  required SortingOrder defaultOrder,
}) {
  if (option == null && order == null) {
    return (defaultOption, defaultOrder);
  }
  return (option ?? SortingOptions.sortName, order ?? SortingOrder.ascending);
}

enum GroupBy {
  none,
  name,
  genres,
  dateAdded,
  tags,
  releaseDate,
  rating,
  type;

  String value(BuildContext context) => switch (this) {
    GroupBy.none => context.localized.none,
    GroupBy.name => context.localized.name,
    GroupBy.genres => context.localized.genre(1),
    GroupBy.dateAdded => context.localized.dateAdded,
    GroupBy.tags => context.localized.tag(1),
    GroupBy.releaseDate => context.localized.releaseDate,
    GroupBy.rating => context.localized.rating(1),
    GroupBy.type => context.localized.type(1),
  };
}

enum SortingOrder {
  ascending,
  descending;

  SortOrder get sortOrder => switch (this) {
    ascending => SortOrder.ascending,
    descending => SortOrder.descending,
  };

  String label(BuildContext context) => switch (this) {
    ascending => context.localized.ascending,
    descending => context.localized.descending,
  };
}

extension ItemFilterExtension on ItemFilter {
  String label(BuildContext context) {
    return switch (this) {
      ItemFilter.isplayed => context.localized.played,
      ItemFilter.isunplayed => context.localized.unPlayed,
      ItemFilter.isresumable => context.localized.resumable,
      _ => "",
    };
  }
}

int sortItems(ItemBaseModel a, ItemBaseModel b, SortingOptions sortingOption, SortingOrder sortingOrder) {
  for (var sortBy in sortingOption.toSortBy) {
    int comparison = 0;
    switch (sortBy) {
      case ItemSortBy.communityrating:
        comparison = (a.overview.communityRating ?? 0).compareTo(b.overview.communityRating ?? 0);
        break;
      case ItemSortBy.criticrating:
        final ratingA = a.overview.criticRating;
        final ratingB = b.overview.criticRating;
        // Unrated items (no OMDb rating on the server) go last in both directions.
        if ((ratingA == null) != (ratingB == null)) {
          return ratingA == null ? 1 : -1;
        }
        comparison = (ratingA ?? 0).compareTo(ratingB ?? 0);
        break;
      case ItemSortBy.isfavoriteorliked:
        comparison = a.userData.isFavourite == b.userData.isFavourite
            ? 0
            : a.userData.isFavourite
            ? 1
            : -1;
        break;
      case ItemSortBy.dateplayed:
        comparison = (a.userData.lastPlayed ?? DateTime(0)).compareTo(b.userData.lastPlayed ?? DateTime(0));
        break;
      case ItemSortBy.playcount:
        comparison = a.userData.playCount.compareTo(b.userData.playCount);
        break;
      case ItemSortBy.premieredate:
      case ItemSortBy.productionyear:
        comparison = (a.overview.productionYear ?? 0).compareTo(b.overview.productionYear ?? 0);
        break;
      case ItemSortBy.runtime:
        comparison = (a.overview.runTime ?? Duration.zero).compareTo(b.overview.runTime ?? Duration.zero);
        break;
      default:
        comparison = a.name.compareTo(b.name);
    }
    if (comparison != 0) {
      return sortingOrder == SortingOrder.ascending ? comparison : -comparison;
    }
  }
  return 0;
}
