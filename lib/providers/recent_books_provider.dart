import 'package:chopper/chopper.dart';
import 'package:collection/collection.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/util/books/recent_books.dart';

part 'recent_books_provider.g.dart';

/// What is new in the series of the "Ajoutés récemment" rows, by folder id.
@Riverpod(keepAlive: true)
class NewBooksBySeries extends _$NewBooksBySeries {
  @override
  Map<String, NewBooks> build() => const {};

  void add(Map<String, NewBooks> news) => state = {...state, ...news};
}

/// The [limit] series and lone books of a library that last received a file, and what is new in each. Jellyfin only
/// lists the files, and doesn't date a folder from its content. [rootId] is the library's own folder.
Future<({List<ItemBaseModel> items, Map<String, NewBooks> news, String? rootId})> fetchRecentBooks(
  JellyService api,
  String libraryId, {
  int limit = 16,
}) async {
  const pageSize = 200;

  /// Series asked for with the files, before knowing which ones are needed: the others take one more request.
  const foldersAtOnce = 60;
  // ponytail: stops after 1,000 files, so a huge first import can leave the row short until something else arrives.
  const maxPages = 5;
  Future<Response<ServerQueryResult>> askPage(int page) => api.itemsGet(
    parentId: libraryId,
    recursive: true,
    includeItemTypes: [BaseItemKind.book],
    sortBy: [ItemSortBy.datecreated],
    sortOrder: [SortOrder.descending],
    startIndex: page * pageSize,
    limit: pageSize,
    fields: [
      ItemFields.parentid,
      ItemFields.datecreated,
      ItemFields.overview,
      ItemFields.tags,
      ItemFields.primaryimageaspectratio,
    ],
  );
  // Together: neither needs the other.
  final firstPage = askPage(0)..ignore();
  Future<Response<ServerQueryResult>> askFolders({String? parentId, List<String>? ids}) => api.itemsGet(
    parentId: parentId,
    ids: ids,
    recursive: parentId == null ? null : false,
    limit: parentId == null ? null : foldersAtOnce,
    fields: [
      ItemFields.parentid,
      ItemFields.tags,
      ItemFields.overview,
      ItemFields.primaryimageaspectratio,
      ItemFields.childcount,
    ],
  );
  final children = (await askFolders(parentId: libraryId)).body?.items ?? const <ItemBaseModel>[];
  final rootId = children.firstOrNull?.parentId;

  final files = <BookModel>[];
  var recent = <RecentSeries>[];
  for (var page = 0; page < maxPages; page++) {
    final response = await (page == 0 ? firstPage : askPage(page));
    final books = response.bodyOrThrow.items.whereType<BookModel>().toList();
    files.addAll(books);
    recent = groupRecentBooks(files, rootId: rootId, now: DateTime.now());
    // One more than shown: the last series may go on in the next page, but its place no longer changes.
    if (recent.length > limit || books.length < pageSize) {
      break;
    }
  }
  recent = recent.take(limit).toList();

  // Most series lie directly in the library, and are known already.
  final folders = {for (final folder in children) folder.id: folder};
  final missing = recent.map((e) => e.folderId).nonNulls.whereNot(folders.containsKey).toList();
  if (missing.isNotEmpty) {
    for (final folder in (await askFolders(ids: missing)).bodyOrThrow.items) {
      folders[folder.id] = folder;
    }
  }
  return (
    rootId: rootId,
    items: [
      for (final entry in recent) entry.folderId == null ? entry.newest : folders[entry.folderId] ?? entry.newest,
    ],
    news: {
      for (final entry in recent)
        ?entry.folderId: newsOf(entry, childCount: folders[entry.folderId]?.childCount, now: DateTime.now()),
    },
  );
}
