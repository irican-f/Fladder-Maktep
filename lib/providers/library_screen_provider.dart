import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:chopper/chopper.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/collection_types.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/recommended_model.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/util/home_data_fetch.dart';
import 'package:fladder/util/localization_helper.dart';

part 'library_screen_provider.freezed.dart';
part 'library_screen_provider.g.dart';

enum LibraryViewType {
  recommended,
  favourites,
  genres;

  const LibraryViewType();

  String label(BuildContext context) => switch (this) {
    LibraryViewType.recommended => context.localized.recommended,
    LibraryViewType.favourites => context.localized.favorites,
    LibraryViewType.genres => context.localized.genre(2),
  };

  IconData get icon => switch (this) {
    LibraryViewType.recommended => IconsaxPlusLinear.star,
    LibraryViewType.favourites => IconsaxPlusLinear.heart,
    LibraryViewType.genres => IconsaxPlusLinear.hierarchy_3,
  };

  IconData get iconSelected => switch (this) {
    LibraryViewType.recommended => IconsaxPlusBold.star,
    LibraryViewType.favourites => IconsaxPlusBold.heart,
    LibraryViewType.genres => IconsaxPlusBold.hierarchy_3,
  };
}

@Freezed(fromJson: false, toJson: false, copyWith: true)
abstract class LibraryScreenModel with _$LibraryScreenModel {
  factory LibraryScreenModel({
    @Default([]) List<ViewModel> views,
    ViewModel? selectedViewModel,
    @Default({LibraryViewType.recommended, LibraryViewType.favourites}) Set<LibraryViewType> viewType,
    @Default([]) List<RecommendedModel> recommendations,
    @Default([]) List<RecommendedModel> genres,
    @Default([]) List<ItemBaseModel> favourites,
  }) = _LibraryScreenModel;
}

@Riverpod(keepAlive: true)
class LibraryScreen extends _$LibraryScreen {
  late final JellyService api = ref.read(jellyApiProvider);

  Timer? _refreshTimer;

  @override
  LibraryScreenModel build() {
    ref.onDispose(() => _refreshTimer?.cancel());
    ref.listen(jellyfinWebSocketProvider, (previous, next) {
      next.whenData(_handleWebSocketEvent);
    });
    return LibraryScreenModel();
  }

  void _handleWebSocketEvent(JellyfinWebSocketEvent event) {
    final selectedView = state.selectedViewModel;
    if (selectedView == null) return;
    final affected = switch (event) {
      JellyfinUserDataChanged() => event.isForUser(ref.read(userProvider)?.id),
      JellyfinLibraryChanged() => event.libraryIds.isEmpty || event.libraryIds.contains(selectedView.id),
      JellyfinWebSocketReconnected() => true,
    };
    if (!affected) return;
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(milliseconds: 750), () => unawaited(loadLibrary(selectedView)));
  }

  Future<void> fetchAllLibraries() async {
    final views = await ref.read(viewsProvider.notifier).fetchViews();
    state = state.copyWith(views: views?.views.toList() ?? []);
    if (state.views.isEmpty) return;
    final viewModel = state.selectedViewModel ?? state.views.firstOrNull;
    if (viewModel == null) return;
    selectLibrary(viewModel);
    await loadLibrary(viewModel);
  }

  Future<void> selectLibrary(ViewModel viewModel) async {
    state = state.copyWith(selectedViewModel: viewModel);
  }

  Future<void> setViewType(Set<LibraryViewType> type) async {
    state = state.copyWith(viewType: type);
  }

  Future<Response?> loadLibrary(ViewModel viewModel) async {
    await Future.wait([
      if (state.viewType.contains(LibraryViewType.recommended)) loadRecommendations(viewModel),
      if (state.viewType.contains(LibraryViewType.favourites)) loadFavourites(viewModel),
      if (state.viewType.contains(LibraryViewType.genres)) loadGenres(viewModel),
    ]);
    return null;
  }

  Future<void> loadResume(ViewModel viewModel) async {}

  Future<void> loadRecommendations(ViewModel viewModel) async {
    final isMovies = viewModel.collectionType == CollectionType.movies;
    final itemKinds = viewModel.collectionType.itemKinds.expand((e) => e.dtoKind).toList();

    final (resume, otherRecommendations, nextUp, latest) = await (
      api.usersUserIdItemsResumeGet(
        parentId: viewModel.id,
        limit: 9,
        enableUserData: true,
        fields: [ItemFields.overview, ItemFields.primaryimageaspectratio],
        enableImageTypes: [ImageType.primary, ImageType.banner, ImageType.screenshot],
        mediaTypes: [MediaType.video],
        enableTotalRecordCount: false,
      ),
      isMovies
          ? fetchMovieRecommendations(api, ref, parentId: viewModel.id, categoryLimit: 6, itemLimit: 9)
          : Future<List<RecommendedModel>>.value(const []),
      // Mixed libraries hold series too: only a movie library has no next-up.
      isMovies
          ? Future.value(null)
          : api.showsNextUpGet(
              parentId: viewModel.id,
              limit: 9,
              imageTypeLimit: 1,
              fields: [ItemFields.mediasourcecount, ItemFields.primaryimageaspectratio, ItemFields.overview],
            ),
      api.usersUserIdItemsGet(
        parentId: viewModel.id,
        sortBy: [ItemSortBy.datelastcontentadded, ItemSortBy.datecreated, ItemSortBy.sortname],
        sortOrder: [SortOrder.descending],
        limit: 9,
        includeItemTypes: itemKinds,
      ),
    ).wait;

    final continueRecommendations = RecommendedModel(
      name: const Continue(),
      posters: resume.body?.items?.map((e) => ItemBaseModel.fromBaseDto(e, ref)).toList() ?? [],
      type: null,
    );
    final nextUpRecommendations = RecommendedModel(
      name: const NextUp(),
      posters: nextUp?.body?.items?.map((e) => ItemBaseModel.fromBaseDto(e, ref)).toList() ?? [],
      type: null,
    );
    final latestRecommendations = RecommendedModel(
      name: const Latest(),
      posters: latest.body?.items?.map((e) => ItemBaseModel.fromBaseDto(e, ref)).toList() ?? [],
      type: null,
    );

    state = state.copyWith(
      recommendations: [continueRecommendations, nextUpRecommendations, latestRecommendations, ...otherRecommendations]
        ..removeWhere((element) => element.posters.isEmpty),
    );
  }

  Future<Response?> loadFavourites(ViewModel viewModel) async {
    final response = await api.itemsGet(
      parentId: viewModel.id,
      isFavorite: true,
      recursive: true,
      limit: 9,
      includeItemTypes: viewModel.collectionType.itemKinds.expand((e) => e.dtoKind).toList(),
      enableImageTypes: [ImageType.primary],
      fields: [ItemFields.mediasourcecount, ItemFields.primaryimageaspectratio, ItemFields.overview],
      enableTotalRecordCount: false,
    );

    state = state.copyWith(favourites: response.body?.items ?? []);
    return response;
  }

  Future<Response?> loadGenres(ViewModel viewModel) async {
    final genres = await api.genresGet(
      sortBy: [ItemSortBy.sortname],
      sortOrder: [SortOrder.ascending],
      includeItemTypes: viewModel.collectionType == CollectionType.movies
          ? [BaseItemKind.movie]
          : [BaseItemKind.series],
      parentId: viewModel.id,
    );

    final filteredGenres =
        (genres.body?.items?.map((item) => GenreItems(id: item.id ?? "", name: item.name ?? "")) ?? []).toList();

    if (filteredGenres.isEmpty) return null;

    final itemKinds = viewModel.collectionType.itemKinds.expand((e) => e.dtoKind).toList();
    // Bounded concurrency (6 in-flight) to avoid saturating Jellyfin/HTTP connection pools on 30+ genres.
    const maxConcurrency = 6;
    final results = List<RecommendedModel?>.filled(filteredGenres.length, null);
    var nextIndex = 0;

    Future<void> worker() async {
      while (true) {
        final idx = nextIndex++;
        if (idx >= filteredGenres.length) return;
        final genre = filteredGenres[idx];
        results[idx] = await fetchGenreRow(
          api,
          name: genre.name,
          genreId: genre.id,
          parentId: viewModel.id,
          includeItemTypes: itemKinds,
          limit: 9,
        );
      }
    }

    await Future.wait(
      List.generate(filteredGenres.length < maxConcurrency ? filteredGenres.length : maxConcurrency, (_) => worker()),
    );

    state = state.copyWith(genres: results.whereType<RecommendedModel>().toList());

    return null;
  }

  void clear() {
    state = LibraryScreenModel();
  }
}
