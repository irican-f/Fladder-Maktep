import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:chopper/chopper.dart';
import 'package:collection/collection.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/util/books/reading_progress.dart';
import 'package:fladder/util/books/series_folder.dart';

class BookProviderModel {
  final List<BookModel> chapters;
  final ItemBaseModel? parentModel;

  /// The library the books are in, for the links that filter it.
  final String? libraryId;

  /// The same series in another language.
  final ({ItemBaseModel item, BookLanguage language})? otherVersion;
  BookProviderModel({this.chapters = const [], this.parentModel, this.libraryId, this.otherVersion});

  BookModel? get book => chapters.firstOrNull;

  /// The series' own type, else that of its books.
  BookType? get type =>
      BookType.fromTags(parentModel?.overview.tags ?? const []) ??
      BookType.fromTags(chapters.expand((e) => e.overview.tags));

  BookLanguage? get language => BookLanguage.of([
    ...?parentModel?.overview.tags,
    ...chapters.expand((e) => e.overview.tags),
  ], parentModel?.name ?? book?.name ?? '');

  /// Without the type, which some files repeat as a genre.
  List<GenreItems> get genres {
    final type = this.type;
    final folder = parentModel?.overview.genreItems ?? const [];
    final all = folder.isNotEmpty ? folder : nextUp?.overview.genreItems ?? const [];
    return all.where((e) => type == null || BookType.fromTag(e.name) != type).toList();
  }

  /// The folder's pictures when it has some, else those of the first book.
  ImagesData? get cover {
    final folder = parentModel?.getPosters;
    return folder?.primary != null || (folder?.backDrop?.isNotEmpty ?? false) ? folder : book?.getPosters;
  }

  /// Behind the page: a real backdrop, else the cover blurred by the server. Sharp, its title would show through.
  late final ImagesData? backdrop = _backdropOf(cover);

  static ImagesData? _backdropOf(ImagesData? cover) {
    final primary = cover?.primary;
    final uri = Uri.tryParse(primary?.path ?? '');
    if (primary == null ||
        (cover?.backDrop?.isNotEmpty ?? false) ||
        uri == null ||
        !uri.isScheme('http') && !uri.isScheme('https')) {
      return cover;
    }
    return ImagesData(
      primary: ImageData(
        path: uri.replace(queryParameters: {...uri.queryParameters, 'blur': '40'}).toString(),
        key: '${primary.key}_blur',
        hash: primary.hash,
      ),
    );
  }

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

  /// Unread chapters are left after [book], but which one follows is unknown: the user picks it.
  bool chooseNext(BookModel book) => progress.chooseNext(book);

  BookProviderModel copyWith({
    List<BookModel>? chapters,
    ValueGetter<ItemBaseModel?>? parentModel,
    String? libraryId,
    ({ItemBaseModel item, BookLanguage language})? otherVersion,
  }) {
    return BookProviderModel(
      chapters: chapters ?? this.chapters,
      parentModel: parentModel != null ? parentModel.call() : this.parentModel,
      libraryId: libraryId ?? this.libraryId,
      otherVersion: otherVersion ?? this.otherVersion,
    );
  }
}

/// The folder of a book, or null for a book lying directly in its library: the other books there are not its series.
/// The parent id of such a book is a hidden folder that matches no library, so this asks for the ancestors, where the
/// server puts the library itself.
Future<ItemBaseModel?> bookFolder(JellyService api, String bookId, Ref? ref) async =>
    (await _bookPlace(api, bookId, ref)).folder;

/// [bookFolder], and the id of the library itself.
Future<({ItemBaseModel? folder, String? libraryId})> _bookPlace(JellyService api, String bookId, Ref? ref) async {
  final ancestors = (await api.itemsItemIdAncestorsGet(itemId: bookId)).bodyOrThrow;
  final parent = ancestors.firstOrNull;
  return (
    folder: switch (parent?.type) {
      null || BaseItemKind.collectionfolder || BaseItemKind.userview || BaseItemKind.userrootfolder => null,
      _ => ItemBaseModel.fromBaseDto(parent!, ref),
    },
    libraryId: ancestors.firstWhereOrNull((e) => e.type == BaseItemKind.collectionfolder)?.id,
  );
}

/// Among [found], the series named like [series] but for the mark of its language, in another language. Beside an
/// English one, a series that says nothing is the French one.
({ItemBaseModel item, BookLanguage language})? otherVersionOf(
  ItemBaseModel series,
  BookLanguage? language,
  List<ItemBaseModel> found,
) {
  String key(ItemBaseModel item) => BookLanguage.withoutMark(item.name).toLowerCase();
  for (final item in found) {
    final other =
        BookLanguage.of(item.overview.tags, item.name) ??
        (language == BookLanguage.english ? BookLanguage.french : null);
    if (item.id != series.id && key(item) == key(series) && other != null && other != language) {
      return (item: item, language: other);
    }
  }
  return null;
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

  /// The folder of the book and its path, once known to be one series.
  ItemBaseModel? _folder;
  String? _folderPath;

  Future<Response?> fetchDetails(BookModel book) async {
    if (state.chapters.isEmpty) {
      state = state.copyWith(parentModel: () => book);
    }

    // Once loaded, the folder is asked for directly: the opened book may have been deleted from the list.
    final loaded = _folder == null ? null : await api.usersUserIdItemsItemIdGet(itemId: _folder!.id);
    var folder = loaded?.body;
    if (folder == null) {
      final place = await _bookPlace(api, book.id, ref);
      folder = place.folder;
      state = state.copyWith(libraryId: place.libraryId);
    }
    if (folder == null) {
      state = state.copyWith(parentModel: () => null, chapters: [await _fetchBook(book.id)]);
      unawaited(_findOtherVersion());
      return null;
    }

    final response = await api.itemsGet(
      parentId: folder.id,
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
    final all = response.bodyOrThrow.items.whereType<BookModel>().toList();
    final opened = all.firstWhereOrNull((e) => e.id == book.id);
    final openedPath = opened?.path;
    final folderPath = _folderPath ?? (openedPath == null ? null : folderOfPath(openedPath));
    final series = folderPath == null ? null : seriesOfFolder(folderPath, all);
    _folder = series == null ? null : folder;
    _folderPath = series == null ? null : folderPath;

    state = state.copyWith(
      // A shelf of several series is not the parent of this one: neither its name nor its favourite apply.
      parentModel: () => _folder,
      chapters: ReadingProgress(series ?? seriesOnShelf(opened ?? await _fetchBook(book.id), all)).books,
    );
    unawaited(_findOtherVersion());
    return response;
  }

  Future<void> _findOtherVersion() async {
    // Jellyfin shows a folder with a single file as a book of that name, here and in the answer below.
    final series = _folder ?? (state.chapters.length == 1 ? state.book : null);
    if (series == null || state.libraryId == null || state.otherVersion != null) {
      return;
    }
    try {
      final found = await api.itemsGet(
        parentId: state.libraryId,
        recursive: true,
        // The exact name comes first, then those that start with it, in order: "(EN)" is before any tome.
        searchTerm: BookLanguage.withoutMark(series.name),
        limit: 50,
        fields: [ItemFields.parentid, ItemFields.tags],
        includeItemTypes: [BaseItemKind.folder, BaseItemKind.book],
      );
      final other = otherVersionOf(series, state.language, found.body?.items ?? const []);
      if (mounted && other != null) {
        state = state.copyWith(otherVersion: other);
      }
    } catch (e) {
      log('Unable to look for another version of the series: $e');
    }
  }

  Future<BookModel> _fetchBook(String id) async =>
      (await api.usersUserIdItemsItemIdGet(itemId: id)).bodyOrThrow as BookModel;
}
