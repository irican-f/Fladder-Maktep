import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';

/// The type tabs above the Ajouter grid; [apiValue] is what `POST /api/add/search` takes as `category`.
enum AddSearchTab {
  all(null),
  movies('movie'),
  series('series'),
  anime('anime'),

  /// Only offered when JellyBot knows books.
  books('book');

  const AddSearchTab(this.apiValue);
  final String? apiValue;
}

/// What a card of the Ajouter grid offers.
class AddCardActions {
  /// "Ajouter": a film not on the server, or a series with at least one season missing from it.
  final bool canAdd;

  /// "Regarder": something of it is on the server and JellyBot gave the item to open.
  final bool canWatch;

  /// "Déjà disponible" badge.
  final bool available;

  const AddCardActions({required this.canAdd, required this.canWatch, required this.available});

  @override
  bool operator ==(Object other) =>
      other is AddCardActions && other.canAdd == canAdd && other.canWatch == canWatch && other.available == available;

  @override
  int get hashCode => Object.hash(canAdd, canWatch, available);

  @override
  String toString() => 'AddCardActions(canAdd: $canAdd, canWatch: $canWatch, available: $available)';
}

bool isSeriesLike(AddTitleDto title) => title.type == AddTitleType.series || title.type == AddTitleType.anime;

/// Seasons JellyBot can add for [title], in order, already-owned ones included.
List<int> addSeasonsOf(AddTitleDto title) =>
    (title.seasons ?? const <AddSeasonDto>[]).map((s) => s.season).nonNulls.toSet().toList()..sort();

bool seasonOnServer(AddTitleDto title, int season) => (title.onServerSeasons ?? const <int>[]).contains(season);

/// Seasons still missing from the server; the first one is preselected in the confirm dialog.
List<int> missingSeasonsOf(AddTitleDto title) =>
    addSeasonsOf(title).where((season) => !seasonOnServer(title, season)).toList();

AddCardActions addCardActionsOf(AddTitleDto title) {
  final available = title.onServer == true || (title.onServerSeasons ?? const <int>[]).isNotEmpty;
  final canWatch = available && (title.jellyfinItemId ?? '').isNotEmpty;
  if (isBookTitle(title)) {
    // Only a series followed everywhere is done. A few tomes on the server don't make it available.
    return AddCardActions(
      canAdd: bookOf(title)?.followed != true,
      canWatch: canWatch,
      available: available && bookIsComplete(bookOf(title)),
    );
  }
  if (!available) {
    return AddCardActions(canAdd: true, canWatch: canWatch, available: false);
  }
  if (!isSeriesLike(title)) {
    return AddCardActions(canAdd: false, canWatch: canWatch, available: true);
  }
  // A series partly on the server keeps Ajouter for its missing seasons. Without a season list JellyBot cannot
  // tell what is missing: Ajouter stays, and the add-time duplicate check has the last word.
  final seasons = addSeasonsOf(title);
  return AddCardActions(
    canAdd: seasons.isEmpty || missingSeasonsOf(title).isNotEmpty,
    canWatch: canWatch,
    available: true,
  );
}

/// "Autres versions (N)" is for admins only; JellyBot only sends `versions` to admins anyway.
bool showOtherVersions(AddTitleDto title, {required bool isAdmin}) =>
    isAdmin && (title.versions ?? const <AddReleaseDto>[]).isNotEmpty;

/// Administration (links, downloads, providers, API clients, live TV source, settings) is for admins only.
bool canSeeJellybotAdministration({required bool? isAdministrator}) => isAdministrator == true;

/// The release to add for [title]: the chosen season's best, else the title's best.
String? releaseRefFor(AddTitleDto title, {int? season}) {
  if (season != null) {
    final perSeason = (title.seasons ?? const <AddSeasonDto>[])
        .where((s) => s.season == season)
        .map((s) => s.best?.releaseRef)
        .nonNulls
        .firstOrNull;
    if (perSeason != null) {
      return perSeason;
    }
  }
  return title.best?.releaseRef;
}

MediaCategory mediaCategoryOf(AddTitleType? type) => switch (type) {
  AddTitleType.series => MediaCategory.show,
  AddTitleType.anime => MediaCategory.anime,
  AddTitleType.book => MediaCategory.book,
  _ => MediaCategory.movie,
};

/// An admin's "Autres versions" row in today's release-list shape, so the existing list and add flow serve it.
ProviderSearchItemDto releaseAsSearchItem(AddReleaseDto release) => ProviderSearchItemDto(
  title: release.title,
  url: release.url,
  thumbnailUrl: release.thumbnailUrl,
  season: release.season,
  quality: release.quality,
  language: release.language,
  year: release.year,
  score: release.score,
);
