import 'dart:developer';

import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/views_provider.dart';

/// Opens the series screen when the folder directly holds books. False when it holds anything else, or is a whole
/// library: the caller then opens it as a folder.
Future<bool> openBookSeries(BuildContext context, String folderId) async {
  final container = ProviderScope.containerOf(context, listen: false);
  // Users without a books library don't pay for the request.
  if (!container.read(viewsProvider).views.any((e) => e.collectionType == CollectionType.books)) {
    return false;
  }
  try {
    final api = container.read(jellyApiProvider);
    final response = await api.itemsGet(
      parentId: folderId,
      includeItemTypes: [BaseItemKind.book],
      recursive: false,
      limit: 1,
      fields: [ItemFields.parentid, ItemFields.tags, ItemFields.overview],
    );
    final book = response.body?.items.firstOrNull;
    if (book == null || await bookFolder(api, book.id, null) == null) {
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
