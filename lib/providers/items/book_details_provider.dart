import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:chopper/chopper.dart';
import 'package:collection/collection.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/repaired_chapters_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/sync/sync_provider_books.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/books/book_unit.dart';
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

  /// Offline, the books that can be opened; null online.
  final Set<String>? onDevice;

  /// Repaired chapters that are not to be offered again.
  final Set<String> leftAside;
  BookProviderModel({
    this.chapters = const [],
    this.parentModel,
    this.libraryId,
    this.otherVersion,
    this.onDevice,
    this.leftAside = const {},
  });

  bool canOpen(BookModel book) => onDevice?.contains(book.id) ?? true;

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

  late final ReadingProgress progress = ReadingProgress(chapters, leftAside: leftAside);

  /// Numbers of the repaired chapters of [tome] that were read, [finished] among them.
  Set<int> readRepairedOf(BookModel tome, {BookModel? finished}) => {
    for (final chapter in progress.repairedOf(tome))
      if (chapter.userData.played || chapter.id == finished?.id) chapter.unit.number,
  };

  /// The repaired chapter to offer on [page], from 1, of [tome]: the one this page belongs to or, when the pages don't
  /// say their chapter, the first one, on a damaged page.
  BookModel? repairedAt(BookModel tome, int page, List<int?>? chapters, {required bool isDamaged}) {
    final offered = progress.repairedOf(tome).where((e) => progress.isOffered(e) && canOpen(e));
    if (chapters == null) {
      return isDamaged ? offered.firstOrNull : null;
    }
    final chapter = chapters.elementAtOrNull(page - 1);
    return chapter == null ? null : offered.firstWhereOrNull((e) => e.unit == BookUnit.chapter(chapter));
  }

  /// The book to resume at, even when it is not on this device.
  BookModel? get nextUp => progress.resume.book ?? book;

  /// The one to open: offline, the first downloaded from there on.
  late final BookModel? openable = _firstOpenable(nextUp, progress.next);

  BookModel? nextChapter(BookModel? currentBook) =>
      currentBook == null ? null : _firstOpenable(progress.next(currentBook), progress.next);

  BookModel? previousChapter(BookModel? currentBook) =>
      currentBook == null ? null : _firstOpenable(progress.previous(currentBook), progress.previous);

  /// Offline, the book that comes next but is not on this device.
  BookModel? missingAfter(BookModel book) => switch (progress.next(book)) {
    final next? when !canOpen(next) => next,
    _ => null,
  };

  BookModel? _firstOpenable(BookModel? from, BookModel? Function(BookModel book) step) {
    final seen = <String>{};
    var book = from;
    while (book != null && !canOpen(book)) {
      book = seen.add(book.id) ? step(book) : null;
    }
    return book;
  }

  /// Unread chapters are left after [book], but which one follows is unknown: the user picks it.
  bool chooseNext(BookModel book) => progress.chooseNext(book);

  BookProviderModel copyWith({
    List<BookModel>? chapters,
    ValueGetter<ItemBaseModel?>? parentModel,
    String? libraryId,
    ({ItemBaseModel item, BookLanguage language})? otherVersion,
    ValueGetter<Set<String>?>? onDevice,
    Set<String>? leftAside,
  }) {
    return BookProviderModel(
      chapters: chapters ?? this.chapters,
      parentModel: parentModel != null ? parentModel.call() : this.parentModel,
      libraryId: libraryId ?? this.libraryId,
      otherVersion: otherVersion ?? this.otherVersion,
      onDevice: onDevice != null ? onDevice.call() : this.onDevice,
      leftAside: leftAside ?? this.leftAside,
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
  BookDetailsProviderNotifier(this.ref) : super(BookProviderModel(leftAside: ref.read(repairedChaptersLeftProvider))) {
    ref.listen(repairedChaptersLeftProvider, (_, next) => state = state.copyWith(leftAside: next));
  }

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

    final offline = ref.read(offlineStateProvider);
    final hasLocalFile = offline && await ref.read(localBookProvider)(book.id) != null;

    // Once loaded, the folder is asked for directly: the opened book may have been deleted from the list.
    final loaded = _folder == null ? null : await api.usersUserIdItemsItemIdGet(itemId: _folder!.id);
    var folder = loaded?.body;
    if (folder == null) {
      final place = await _bookPlace(api, book.id, ref);
      folder = place.folder;
      state = state.copyWith(libraryId: place.libraryId);
    }
    if (folder == null) {
      state = state.copyWith(
        parentModel: () => null,
        chapters: [await _fetchBook(book.id)],
        onDevice: () => offline ? {if (hasLocalFile) book.id} : null,
      );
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
    var all = response.bodyOrThrow.items.whereType<BookModel>().toList();
    Set<String>? onDevice;
    if (offline) {
      (books: all, :onDevice) = await ref.read(syncProvider.notifier).offlineSeries(folder.id);
    } else if (!kIsWeb) {
      unawaited(_refreshDownloads(folder.id));
    }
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
      onDevice: () => onDevice,
    );
    unawaited(_findOtherVersion());
    return response;
  }

  /// What is on the device follows the server: reading state, and files repaired since.
  Future<void> _refreshDownloads(String folderId) async {
    try {
      final sync = ref.read(syncProvider.notifier);
      if (await sync.getSyncedItem(folderId) case final folder?) {
        await sync.refreshBooks(folder);
      }
    } catch (e) {
      log('Unable to compare the downloaded books: $e');
    }
  }

  Future<void> _findOtherVersion() async {
    // Jellyfin shows a folder with a single file as a book of that name, here and in the answer below.
    final series = _folder ?? (state.chapters.length == 1 ? state.book : null);
    if (series == null || state.libraryId == null || state.otherVersion != null || ref.read(offlineStateProvider)) {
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
