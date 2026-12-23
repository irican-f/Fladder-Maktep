import 'dart:io';

import 'package:chopper/chopper.dart';
import 'package:collection/collection.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/util/books/reading_progress.dart';

class BookProviderModel {
  final List<BookModel> chapters;
  final ItemBaseModel? parentModel;
  BookProviderModel({this.chapters = const [], this.parentModel});

  BookModel? get book => chapters.firstOrNull;

  ImagesData? get cover => parentModel?.getPosters ?? book?.getPosters;

  List<BookModel> get allBooks {
    if (chapters.isEmpty) return [book].nonNulls.toList();
    return chapters;
  }

  bool get collectionPlayed {
    if (chapters.isEmpty) return book?.userData.played ?? false;
    for (var i = 0; i < chapters.length; i++) {
      if (!chapters[i].userData.played) {
        return false;
      }
    }
    return true;
  }

  late final ReadingProgress progress = ReadingProgress(chapters);

  BookModel? get nextUp => progress.resume.book ?? book;

  BookModel? nextChapter(BookModel? currentBook) => currentBook == null ? null : progress.next(currentBook);

  BookModel? previousChapter(BookModel? currentBook) => currentBook == null ? null : progress.previous(currentBook);

  BookProviderModel copyWith({List<BookModel>? chapters, ValueGetter<ItemBaseModel?>? parentModel}) {
    return BookProviderModel(
      chapters: chapters ?? this.chapters,
      parentModel: parentModel != null ? parentModel.call() : this.parentModel,
    );
  }
}

/// The folder of a book, or null for a book lying directly in its library: the other books there are not its series.
/// The parent id of such a book is a hidden folder that matches no library, so this asks for the ancestors, where the
/// server puts the library itself.
Future<ItemBaseModel?> bookFolder(JellyService api, String bookId, Ref? ref) async {
  final parent = (await api.itemsItemIdAncestorsGet(itemId: bookId)).bodyOrThrow.firstOrNull;
  return switch (parent?.type) {
    null || BaseItemKind.collectionfolder || BaseItemKind.userview || BaseItemKind.userrootfolder => null,
    _ => ItemBaseModel.fromBaseDto(parent!, ref),
  };
}

final bookDetailsProvider = StateNotifierProvider.autoDispose
    .family<BookDetailsProviderNotifier, BookProviderModel, String>((ref, id) {
      return BookDetailsProviderNotifier(ref);
    });

class BookDetailsProviderNotifier extends StateNotifier<BookProviderModel> {
  BookDetailsProviderNotifier(this.ref) : super(BookProviderModel());

  final Ref ref;

  late Directory savedDirectory;

  late final JellyService api = ref.read(jellyApiProvider);

  Future<Response?> fetchDetails(BookModel book) async {
    final loadedFolder = state.chapters.isEmpty ? null : state.parentModel;
    if (state.chapters.isEmpty) {
      state = state.copyWith(parentModel: () => book);
    }

    // Once loaded, the folder is asked for directly: the opened book may have been deleted from the list.
    final loaded = loadedFolder == null ? null : await api.usersUserIdItemsItemIdGet(itemId: loadedFolder.id);
    final parentModel = loaded?.body ?? await bookFolder(api, book.id, ref);

    Response<ServerQueryResult>? siblingsResponse;
    if (parentModel != null) {
      siblingsResponse = await api.itemsGet(
        parentId: parentModel.id,
        recursive: true,
        sortBy: SortingOptions.sortName.toSortBy,
        fields: [
          ItemFields.genres,
          ItemFields.parentid,
          ItemFields.tags,
          ItemFields.datecreated,
          ItemFields.datelastmediaadded,
          ItemFields.parentid,
          ItemFields.overview,
          ItemFields.originaltitle,
          ItemFields.primaryimageaspectratio,
          ItemFields.path,
        ],
        includeItemTypes: [BaseItemKind.book],
      );
    } else {
      siblingsResponse = null;
    }

    final books = siblingsResponse != null
        ? siblingsResponse.bodyOrThrow.items
        : [(await api.usersUserIdItemsItemIdGet(itemId: book.id)).bodyOrThrow];

    state = state.copyWith(
      parentModel: () => parentModel,
      chapters: ReadingProgress(books.whereType<BookModel>().toList()).books,
    );

    return siblingsResponse;
  }
}
