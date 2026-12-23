import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/library_filter_model.dart';
import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/util/map_bool_helper.dart';

ViewModel _view(String id, CollectionType type) => ViewModel(
  id: id,
  name: id,
  serverId: '',
  dateCreated: DateTime(2026),
  canDelete: false,
  canDownload: false,
  parentId: '',
  collectionType: type,
  playAccess: PlayAccess.full,
  recentlyAdded: const [],
  imageData: null,
  childCount: 0,
  path: '',
);

void main() {
  test('read from the tags whatever the case, first in the order of the list when there are two', () {
    expect(BookType.fromTags(['Seinen', 'chapters:1-9', 'manga']), BookType.manga);
    expect(BookType.fromTags(['LIGHT NOVEL']), BookType.lightNovel);
    expect(BookType.fromTags(['Roman', 'BD']), BookType.bd);
    expect(BookType.fromTags(['Mangaka', 'Romance']), isNull);
    expect(BookType.fromTags([]), isNull);
  });

  test('the tags are the ones JellyBot writes', () {
    expect(BookType.values.map((e) => e.tag), [
      'Manga',
      'Webtoon',
      'Manhwa',
      'Manhua',
      'BD',
      'Comics',
      'Light novel',
      'Roman',
    ]);
  });

  test('names', () {
    expect(BookType.novel.label(lookupAppLocalizations(const Locale('fr'))), 'Roman');
    expect(BookType.novel.label(lookupAppLocalizations(const Locale('en'))), 'Novel');
    expect(BookType.bd.label(lookupAppLocalizations(const Locale('en'))), 'BD');
  });

  test('language: from the tags, else the mark of the English version', () {
    expect(BookLanguage.of(['Manga', 'français'], 'One Piece'), BookLanguage.french);
    expect(BookLanguage.of(['Anglais'], 'One Piece'), BookLanguage.english);
    expect(BookLanguage.of(['Manga'], 'Solo Leveling (EN)'), BookLanguage.english);
    expect(BookLanguage.of(['Manga'], 'Solo Leveling (EN) T01'), BookLanguage.english);
    expect(BookLanguage.of(['Manga'], 'Solo Leveling'), isNull);
    expect(BookLanguage.withoutMark('Solo Leveling (EN)'), 'Solo Leveling');
    expect(BookLanguage.withoutMark('Solo Leveling (EN) T01'), 'Solo Leveling T01');
    expect(BookLanguage.withoutMark('Enfer (Encre)'), 'Enfer (Encre)');
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(BookLanguage.values.map((e) => e.label(fr)), ['Français', 'Anglais']);
    expect(BookLanguage.values.map((e) => e.readIn(fr)), ['Lire en français', 'Lire en anglais']);
  });

  test('types and languages are selected and cleared apart', () {
    const tags = {'Anglais': false, 'Français': false, 'Manga': false, 'Papier': true};
    expect(tags.bookLanguages, [BookLanguage.french, BookLanguage.english]);
    final both = tags.toggleBookTag(BookType.manga).toggleBookTag(BookLanguage.english);
    expect(both.selectedBookLanguages, {BookLanguage.english});
    expect(both.selectedBookTypes, {BookType.manga});
    expect(both.clearBookTags<BookType>().included, ['Anglais', 'Papier']);
    expect(both.clearBookTags<BookLanguage>().included, ['Manga', 'Papier']);
    expect(both.withoutBookTags, {'Papier': true});
  });

  group('type filter', () {
    const tags = {'BD': false, 'Papier': true, 'Roman': false, 'manga': false};

    test('types of the library, in order', () {
      expect(tags.bookTypes, [BookType.manga, BookType.bd, BookType.novel]);
      expect(const {'Papier': true}.bookTypes, isEmpty);
    });

    test('several at once, back to none, ordinary tags untouched', () {
      final two = tags.toggleBookTag(BookType.manga).toggleBookTag(BookType.bd);
      expect(two.selectedBookTypes, {BookType.manga, BookType.bd});
      expect(two.included, ['BD', 'Papier', 'manga']);
      expect(two.toggleBookTag(BookType.bd).included, ['Papier', 'manga']);
      expect(two.clearBookTags<BookType>(), tags);
      expect(two.withoutBookTags, {'Papier': true});
    });

    test('a link selects the type however the library writes it, and even when it does not list it', () {
      expect(tags.selectBookTagsOf(const {'Manga': true}).included, ['Papier', 'manga']);
      expect(const {'Papier': false}.selectBookTagsOf(const {'Manga': true}).included, ['Manga']);
      expect(tags.selectBookTagsOf(const {'Papier': true}), tags);
      const link = LibraryFilterModel(tags: {'Manga': true});
      expect(const LibraryFilterModel(tags: tags).loadModel(link, books: true).tags.included, ['manga']);
      // Films: only the very same tag, as before books.
      expect(const LibraryFilterModel(tags: tags).loadModel(link).tags.included, isEmpty);
    });
  });

  group('library', () {
    LibrarySearchModel library(CollectionType type, Map<String, bool> tags) => LibrarySearchModel(
      views: {_view('a', type): true, _view('b', CollectionType.movies): false},
      filters: LibraryFilterModel(tags: tags),
    );

    test('in a books library the types leave the panel, but count as a filter to clear', () {
      final model = library(CollectionType.books, const {'Manga': true, 'Papier': false});
      expect(model.isBooksLibrary, isTrue);
      expect(model.panelTags, {'Papier': false});
      expect(model.activeFilterCount, 0);
      expect(model.hasActiveFilters, isTrue);
      expect(model.clearFiltersKeepTab().filters.tags.included, isEmpty);
    });

    test('elsewhere nothing changes', () {
      final model = library(CollectionType.movies, const {'Manga': true, 'Papier': false});
      expect(model.isBooksLibrary, isFalse);
      expect(model.panelTags, {'Manga': true, 'Papier': false});
      expect(model.activeFilterCount, 1);
      expect(const LibrarySearchModel().isBooksLibrary, isFalse);
    });
  });
}
