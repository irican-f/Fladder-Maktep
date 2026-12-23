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

  group('type filter', () {
    const tags = {'BD': false, 'Papier': true, 'Roman': false, 'manga': false};

    test('types of the library, in order', () {
      expect(tags.bookTypes, [BookType.manga, BookType.bd, BookType.novel]);
      expect(const {'Papier': true}.bookTypes, isEmpty);
    });

    test('several at once, back to none, ordinary tags untouched', () {
      final two = tags.toggleBookType(BookType.manga).toggleBookType(BookType.bd);
      expect(two.selectedBookTypes, {BookType.manga, BookType.bd});
      expect(two.included, ['BD', 'Papier', 'manga']);
      expect(two.toggleBookType(BookType.bd).included, ['Papier', 'manga']);
      expect(two.clearBookTypes(), tags);
      expect(two.withoutBookTypes, {'Papier': true});
    });

    test('a link selects the type however the library writes it, and even when it does not list it', () {
      expect(tags.selectBookTypesOf(const {'Manga': true}).included, ['Papier', 'manga']);
      expect(const {'Papier': false}.selectBookTypesOf(const {'Manga': true}).included, ['Manga']);
      expect(tags.selectBookTypesOf(const {'Papier': true}), tags);
      final loaded = const LibraryFilterModel(tags: tags).loadModel(const LibraryFilterModel(tags: {'Manga': true}));
      expect(loaded.tags.included, ['manga']);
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
