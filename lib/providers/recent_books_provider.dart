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
/// lists the files, and doesn't date a folder from its content.
Future<({List<ItemBaseModel> items, Map<String, NewBooks> news})> fetchRecentBooks(
  JellyService api,
  String libraryId, {
  int limit = 16,
}) async {
  const pageSize = 200;
  // ponytail: stops after 1,000 files, so a huge first import can leave the row short until something else arrives.
  const maxPages = 5;
  final child = await api.itemsGet(
    parentId: libraryId,
    recursive: false,
    limit: 1,
    fields: [ItemFields.parentid],
    enableImages: false,
  );
  final rootId = child.body?.items.firstOrNull?.parentId;

  final files = <BookModel>[];
  var recent = <RecentSeries>[];
  for (var page = 0; page < maxPages; page++) {
    final response = await api.itemsGet(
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
    final books = response.bodyOrThrow.items.whereType<BookModel>().toList();
    files.addAll(books);
    recent = groupRecentBooks(files, rootId: rootId, now: DateTime.now());
    // One more than shown: the last series may go on in the next page, but its place no longer changes.
    if (recent.length > limit || books.length < pageSize) {
      break;
    }
  }
  recent = recent.take(limit).toList();

  final folderIds = recent.map((e) => e.folderId).nonNulls.toList();
  final folders = folderIds.isEmpty
      ? const <ItemBaseModel>[]
      : (await api.itemsGet(
          ids: folderIds,
          fields: [
            ItemFields.parentid,
            ItemFields.tags,
            ItemFields.overview,
            ItemFields.primaryimageaspectratio,
            ItemFields.childcount,
          ],
        )).bodyOrThrow.items;
  final byId = {for (final folder in folders) folder.id: folder};
  return (
    items: [for (final entry in recent) entry.folderId == null ? entry.newest : byId[entry.folderId] ?? entry.newest],
    news: {
      for (final entry in recent)
        ?entry.folderId: newsOf(entry, childCount: byId[entry.folderId]?.childCount, now: DateTime.now()),
    },
  );
}
