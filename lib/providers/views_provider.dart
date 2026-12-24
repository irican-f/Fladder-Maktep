import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/models/views_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/recent_books_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/providers/user_provider.dart';

//Known supported collection types
const enableCollectionTypes = {
  CollectionType.movies,
  CollectionType.books,
  CollectionType.tvshows,
  CollectionType.homevideos,
  CollectionType.boxsets,
  CollectionType.playlists,
  CollectionType.photos,
  CollectionType.livetv,
  CollectionType.folders,
  CollectionType.music,
  CollectionType.musicvideos,
};

final viewsProvider = StateNotifierProvider<ViewsNotifier, ViewsModel>((ref) {
  return ViewsNotifier(ref);
});

class ViewsNotifier extends StateNotifier<ViewsModel> {
  ViewsNotifier(this.ref) : super(ViewsModel());

  final Ref ref;

  late final JellyService api = ref.read(jellyApiProvider);

  final _requests = LatestRequests();
  Future<ViewsModel?>? _inFlightFetch;

  Future<ViewsModel?> fetchViews() {
    final existing = _inFlightFetch;
    if (existing != null) return existing;
    final future = _doFetchViews();
    _inFlightFetch = future;
    return future.whenComplete(() {
      if (identical(_inFlightFetch, future)) {
        _inFlightFetch = null;
      }
    });
  }

  Future<ViewsModel?> _doFetchViews() async {
    state = state.copyWith(loading: true);
    try {
      final showAllCollections = ref.read(clientSettingsProvider.select((value) => value.showAllCollectionTypes));
      final response = await api.usersUserIdViewsGet();
      final previousViews = {for (final view in state.views) view.id: view};
      final newList = response.body?.items
              ?.map((e) => ViewModel.fromBodyDto(e, ref))
              .where((element) => showAllCollections ? true : enableCollectionTypes.contains(element.collectionType))
              .map((e) => e.copyWith(recentlyAdded: previousViews[e.id]?.recentlyAdded))
              .toList() ??
          [];

      final ordered = _applyLibraryOrdering(newList);
      final user = ref.read(userProvider);
      final dashboard = ordered.where((element) => !(user?.latestItemsExcludes.contains(element.id) ?? true)).toList();

      state = state.copyWith(views: ordered, dashboardViews: dashboard, loading: false);
      return state;
    } catch (e) {
      state = state.copyWith(loading: false);
      return state;
    }
  }

  /// [onBooks] gets the rows of the books, for a caller that doesn't wait for them; without it, they are waited for.
  Future<void> fetchRecentlyAdded({
    Set<String> libraryIds = const {},
    void Function(Future<void> books)? onBooks,
  }) async {
    final booksPage = ref.read(homeSettingsProvider).booksPage;
    final views = state.dashboardViews.where(
      (view) =>
          (libraryIds.isEmpty || libraryIds.contains(view.id)) &&
          (view.collectionType != CollectionType.books || !booksPage),
    );
    if (views.isEmpty) return;
    final revision = _requests.startAll(views.map((view) => view.id));
    // On their own: several requests, which the other rows neither wait for nor depend on.
    final books = Future.wait([
      for (final view in views)
        if (view.collectionType == CollectionType.books) _fetchRecentBooks(view.id, revision),
    ]);
    onBooks?.call(books);
    try {
      final recentlyAdded = Map.fromEntries(
        await Future.wait(
          views.where((view) => view.collectionType != CollectionType.books).map((e) async {
            final recents = await api.usersUserIdItemsLatestGet(
              parentId: e.id,
              imageTypeLimit: 1,
              limit: 16,
              enableImageTypes: [ImageType.primary, ImageType.backdrop, ImageType.thumb],
              fields: [
                ItemFields.parentid,
                ItemFields.mediastreams,
                ItemFields.mediasources,
                ItemFields.candelete,
                ItemFields.candownload,
                ItemFields.primaryimageaspectratio,
                ItemFields.overview,
              ],
            );
            return MapEntry(
              e.id,
              recents.body?.map((e) => ItemBaseModel.fromBaseDto(e, ref)).toList() ?? <ItemBaseModel>[],
            );
          }),
        ),
      )..removeWhere((id, _) => !_requests.isLatest(id, revision));

      _showRecents(recentlyAdded);
    } catch (_) {}
    if (onBooks == null) {
      await books;
    }
  }

  /// Without an answer, the row keeps what it shows.
  Future<void> _fetchRecentBooks(String viewId, int revision) async {
    try {
      final recent = await fetchRecentBooks(api, viewId);
      if (_requests.isLatest(viewId, revision)) {
        ref.read(newBooksBySeriesProvider.notifier).add(recent.news);
        _showRecents({viewId: recent.items});
      }
    } catch (e) {
      log('Unable to load the recent books: $e');
    }
  }

  void _showRecents(Map<String, List<ItemBaseModel>> recentlyAdded) {
    ViewModel withRecents(ViewModel view) =>
        recentlyAdded.containsKey(view.id) ? view.copyWith(recentlyAdded: recentlyAdded[view.id]) : view;

    state = state.copyWith(
      views: state.views.map(withRecents).toList(),
      dashboardViews: state.dashboardViews.map(withRecents).toList(),
    );
  }

  void updateRecentlyAddedItems(ItemBaseModel Function(ItemBaseModel) update) {
    ViewModel updateView(ViewModel view) => view.copyWith(recentlyAdded: view.recentlyAdded.map(update).toList());

    state = state.copyWith(
      views: state.views.map(updateView).toList(),
      dashboardViews: state.dashboardViews.map(updateView).toList(),
    );
  }

  void removeRecentlyAddedItems(Set<String> ids) {
    if (ids.isEmpty) return;
    ViewModel removeFromView(ViewModel view) =>
        view.copyWith(recentlyAdded: view.recentlyAdded.where((item) => !ids.contains(item.id)).toList());

    state = state.copyWith(
      views: state.views.map(removeFromView).toList(),
      dashboardViews: state.dashboardViews.map(removeFromView).toList(),
    );
  }

  List<ViewModel> _applyLibraryOrdering(List<ViewModel> views) {
    final orderedViews = ref.read(userProvider)?.userConfiguration?.orderedViews ?? [];
    if (orderedViews.isEmpty) return views;

    final viewMap = {for (var v in views) v.id: v};
    final ordered = <ViewModel>[];

    for (final id in orderedViews) {
      final view = viewMap.remove(id);
      if (view != null) ordered.add(view);
    }
    ordered.addAll(viewMap.values);
    return ordered;
  }

  void clear() {
    _requests.clear();
    state = ViewsModel();
  }
}
