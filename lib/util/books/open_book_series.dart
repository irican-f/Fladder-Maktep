import 'dart:developer';

import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/util/books/series_folder.dart';

/// Opens the series screen when the books lying directly in the folder are one series. False for a shelf of several
/// ones, for anything else and for a whole library: the caller then opens it as a folder.
Future<bool> openBookSeries(BuildContext context, String folderId) async {
  final container = ProviderScope.containerOf(context, listen: false);
  // Users without a books library don't pay for the request.
  if (!container.read(offlineStateProvider) &&
      !container.read(viewsProvider).views.any((e) => e.collectionType == CollectionType.books)) {
    return false;
  }
  try {
    final api = container.read(jellyApiProvider);
    // One direct book first: most folders hold none, and the answer is quick.
    final direct = await api.itemsGet(
      parentId: folderId,
      includeItemTypes: [BaseItemKind.book],
      recursive: false,
      limit: 1,
      fields: [ItemFields.parentid, ItemFields.tags, ItemFields.overview],
    );
    final book = direct.body?.items.whereType<BookModel>().firstOrNull;
    final path = book?.path;
    if (book == null || path == null || await bookFolder(api, book.id, null) == null) {
      return false;
    }
    final all = await api.itemsGet(
      parentId: folderId,
      includeItemTypes: [BaseItemKind.book],
      recursive: true,
      enableImages: false,
      enableUserData: false,
    );
    final books = all.body?.items.whereType<BookModel>().toList() ?? [];
    if (seriesOfFolder(folderOfPath(path), books) == null) {
      return false;
    }
    if (context.mounted) {
      book.navigateTo(context);
    }
    return true;
  } catch (e, s) {
    log('Failed to look for books in the folder', error: e, stackTrace: s);
    return false;
  }
}
