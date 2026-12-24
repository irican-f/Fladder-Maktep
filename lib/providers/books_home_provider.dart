import 'dart:async';
import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/books/next_books.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/books_page_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/recent_books_provider.dart';
import 'package:fladder/providers/repaired_chapters_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/util/books/recent_books.dart';

part 'books_home_provider.g.dart';

/// What the page Livres shows. A list is null until it came.
class BooksHomeModel {
  final List<ItemBaseModel>? resume;
  final List<ItemBaseModel>? next;
  final List<ItemBaseModel>? recent;

  /// What is new in the series of [recent], by folder id.
  final Map<String, NewBooks> news;

  /// The types and languages of the books, as the library's tag filter has them, none selected.
  final Map<String, bool> tags;
  final List<String> libraryIds;
  final bool loading;

  /// Nothing came: the server is lost, or refuses.
  final Object? error;

  const BooksHomeModel({
    this.resume,
    this.next,
    this.recent,
    this.news = const {},
    this.tags = const {},
    this.libraryIds = const [],
    this.loading = false,
    this.error,
  });

  bool get isLoaded => resume != null && next != null && recent != null;

  BooksHomeModel copyWith({
    List<ItemBaseModel>? resume,
    List<ItemBaseModel>? next,
    List<ItemBaseModel>? recent,
    Map<String, NewBooks>? news,
    Map<String, bool>? tags,
    List<String>? libraryIds,
    bool? loading,
    Object? Function()? error,
  }) => BooksHomeModel(
    resume: resume ?? this.resume,
    next: next ?? this.next,
    recent: recent ?? this.recent,
    news: news ?? this.news,
    tags: tags ?? this.tags,
    libraryIds: libraryIds ?? this.libraryIds,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
  );
}

/// The page Livres. Nothing is asked for before it opens, nor while it is not on screen.
@Riverpod(keepAlive: true)
class BooksHome extends _$BooksHome {
  static const _limit = 16;

  /// On screen: only then does it follow what changes on the server. It is refreshed each time it comes back.
  bool isShown = false;
  bool _isCovered = false;
  bool _missed = false;

  /// A reader or a dialog is over the page: what changes meanwhile is asked for once, when it closes.
  set isCovered(bool value) {
    _isCovered = value;
    if (!value && _missed) {
      _missed = false;
      refreshSoon();
    }
  }

  Timer? _changed;
  Future<void>? _refreshing;
  Object _account = Object();

  @override
  BooksHomeModel build() {
    ref.watch(userProvider.select((user) => (user?.id, user?.credentials.serverId)));
    _account = Object();
    _refreshing = null;
    ref.listen(jellyfinWebSocketProvider, (_, next) => next.whenData(_onServerEvent));
    // They could not be read when the page asked for them.
    ref.listen(hasBooksLibraryProvider, (_, hasBooks) {
      if (hasBooks && isShown && !state.loading && !state.isLoaded) {
        refresh();
      }
    });
    ref.onDispose(() => _changed?.cancel());
    return const BooksHomeModel();
  }

  void _onServerEvent(JellyfinWebSocketEvent event) {
    final concernsBooks = switch (event) {
      JellyfinUserDataChanged() => event.isForUser(ref.read(userProvider)?.id),
      JellyfinLibraryChanged() => event.libraryIds.isEmpty || event.libraryIds.any(state.libraryIds.contains),
      JellyfinWebSocketReconnected() => true,
    };
    if (concernsBooks) {
      refreshSoon();
    }
  }

  /// One refresh for several changes in a row.
  void refreshSoon() {
    if (!isShown || !state.isLoaded) {
      return;
    }
    _changed?.cancel();
    if (_isCovered) {
      _missed = true;
    } else {
      _changed = Timer(const Duration(seconds: 1), () => _isCovered ? _missed = true : refresh());
    }
  }

  /// What is shown stays until its new version comes, and when it does not come.
  ///
  /// [isBack]: the server was lost until now, and a refresh under way may have got the downloads for an answer.
  Future<void> refresh({bool isBack = false}) {
    if (_refreshing case final running?) {
      return isBack ? running.then((_) => refresh()) : running;
    }
    late final Future<void> mine;
    return _refreshing = mine = _refresh().whenComplete(() {
      // Another account has its own.
      if (identical(_refreshing, mine)) {
        _refreshing = null;
      }
    });
  }

  Future<void> _refresh() async {
    // Offline, the lists are those of the downloads: they would empty the page.
    if (state.isLoaded && ref.read(offlineStateProvider)) {
      return;
    }
    final account = _account;
    bool isCurrent() => ref.mounted && identical(account, _account);
    state = state.copyWith(loading: true, error: () => null);
    Object? error;
    Future<T?> optional<T>(Future<T> answer) => answer.then<T?>((value) => value).catchError((Object e) {
      log('Unable to load a row of Livres', error: e);
      error = e;
      return null;
    });

    final api = ref.read(jellyApiProvider);
    // Asked for at once: it doesn't depend on the libraries.
    final resume = optional(_fetchResume(api)).then((items) {
      if (isCurrent() && items != null) {
        state = state.copyWith(resume: items);
      }
      return items;
    });
    if (ref.read(viewsProvider).views.isEmpty) {
      await ref.read(viewsProvider.notifier).fetchViews();
      if (!isCurrent()) return;
      if (ref.read(viewsProvider).views.isEmpty) {
        final resumed = await resume;
        if (isCurrent()) {
          state = state.copyWith(loading: false, error: () => resumed == null ? error : null);
        }
        return;
      }
    }
    final libraries = [
      for (final view in ref.read(viewsProvider).views)
        if (view.collectionType == CollectionType.books) view.id,
    ];
    state = state.copyWith(libraryIds: libraries);

    final recents = [for (final id in libraries) optional(fetchRecentBooks(api, id))];
    final next = [for (final (index, id) in libraries.indexed) optional(_fetchNext(api, id, recents[index], resume))];
    final (recentParts, nextParts, resumed) = await (Future.wait(recents), Future.wait(next), resume).wait;
    if (!isCurrent()) return;
    final recentRows = recentParts.nonNulls.toList();
    final nextRows = nextParts.nonNulls.toList();
    state = state.copyWith(
      recent: recentRows.isEmpty && libraries.isNotEmpty ? null : [for (final part in recentRows) ...part.items],
      news: recentRows.isEmpty ? null : {for (final part in recentRows) ...part.news},
      next: nextRows.isEmpty && libraries.isNotEmpty ? null : [for (final part in nextRows) ...part.books],
      tags: nextRows.isEmpty ? null : {for (final part in nextRows) ...part.tags},
      loading: false,
      error: () => resumed == null && recentRows.isEmpty && nextRows.isEmpty ? error : null,
    );
  }

  static const _fields = [
    ItemFields.parentid,
    ItemFields.path,
    ItemFields.tags,
    ItemFields.overview,
    ItemFields.candownload,
    ItemFields.primaryimageaspectratio,
  ];

  Future<List<ItemBaseModel>> _fetchResume(JellyService api) async {
    final response = await api.usersUserIdItemsResumeGet(
      fields: _fields,
      mediaTypes: [MediaType.book],
      enableTotalRecordCount: false,
      limit: _limit,
    );
    return response.bodyOrThrow.items?.map((e) => ItemBaseModel.fromBaseDto(e, ref)).toList() ?? const [];
  }

  /// Two requests, whatever the number of series: every file of the library, as light as they come, then the covers of
  /// the books chosen. Jellyfin has no "next up" for books, and lists the files of one folder at a time.
  Future<({List<ItemBaseModel> books, Map<String, bool> tags})> _fetchNext(
    JellyService api,
    String libraryId,
    Future<({List<ItemBaseModel> items, Map<String, NewBooks> news, String? rootId})?> recent,
    Future<List<ItemBaseModel>?> resume,
  ) async {
    final response = await api.itemsGet(
      parentId: libraryId,
      recursive: true,
      includeItemTypes: [BaseItemKind.book],
      fields: [ItemFields.parentid, ItemFields.path, ItemFields.tags],
      enableImages: false,
      enableTotalRecordCount: false,
    );
    final files = response.bodyOrThrow.items.whereType<BookModel>().toList();
    final tags = {
      for (final file in files)
        for (final tag in file.overview.tags)
          if (BookTag.of(tag) != null) tag: false,
    };
    final chosen = nextBooks(
      files,
      rootId: (await recent)?.rootId,
      leftAside: ref.read(repairedChaptersLeftProvider),
      except: {...?(await resume)?.map((e) => e.id)},
      limit: _limit,
    );
    if (chosen.isEmpty) {
      return (books: const <ItemBaseModel>[], tags: tags);
    }
    final covers = await api.itemsGet(ids: chosen.map((e) => e.id).toList(), fields: _fields);
    final byId = {for (final item in covers.body?.items ?? const <ItemBaseModel>[]) item.id: item};
    return (books: [for (final book in chosen) byId[book.id] ?? book], tags: tags);
  }
}
