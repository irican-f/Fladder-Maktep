import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/items/folder_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/items/book_details_provider.dart';

OverviewModel _overview(List<String> tags, List<String> genres) => OverviewModel(
  tags: tags,
  genreItems: [for (final genre in genres) GenreItems(id: genre, name: genre)],
);

BookProviderModel _series({required OverviewModel book, OverviewModel? folder}) => BookProviderModel(
  parentModel: folder == null
      ? null
      : FolderModel(
          items: const [],
          overview: folder,
          parentId: null,
          playlistId: null,
          images: null,
          childCount: null,
          primaryRatio: null,
          userData: const UserData(),
          name: 'One Piece',
          id: 'folder',
        ),
  chapters: [
    BookModel(
      name: 'T01',
      id: '1',
      parentName: null,
      overview: book,
      parentId: null,
      playlistId: null,
      images: null,
      childCount: null,
      primaryRatio: null,
      userData: const UserData(),
      canDownload: false,
      canDelete: false,
    ),
  ],
);

void main() {
  List<String> genres(BookProviderModel model) => model.genres.map((e) => e.name).toList();

  test('the folder decides, the books when it says nothing', () {
    final both = _series(book: _overview(['BD'], ['Humour']), folder: _overview(['Manga'], ['Aventure']));
    expect(both.type, BookType.manga);
    expect(genres(both), ['Aventure']);
    final book = _series(book: _overview(['chapters:1-9', 'BD'], ['Humour']), folder: _overview([], []));
    expect(book.type, BookType.bd);
    expect(genres(book), ['Humour']);
    expect(_series(book: _overview(['Roman'], [])).type, BookType.novel);
    expect(_series(book: _overview([], [])).type, isNull);
  });

  test('a type repeated as a genre is not shown twice', () {
    expect(genres(_series(book: _overview(['Manga'], ['manga', 'Action']))), ['Action']);
    expect(genres(_series(book: _overview([], ['Manga']))), ['Manga']);
  });

  group('the other version of a series', () {
    FolderModel folder(String name, [List<String> tags = const []]) => FolderModel(
      items: const [],
      overview: OverviewModel(tags: tags),
      parentId: null,
      playlistId: null,
      images: null,
      childCount: null,
      primaryRatio: null,
      userData: const UserData(),
      name: name,
      id: name,
    );
    final french = folder('Solo Leveling', ['Webtoon', 'Français']);
    final english = folder('Solo Leveling (EN)', ['Webtoon', 'Anglais']);
    final others = [
      folder('Solo Leveling Ragnarok (EN)', ['Anglais']),
      folder('Solo Leveling T01', ['Anglais']),
    ];

    test('same name without the mark, in another language', () {
      final found = [...others, french, english];
      expect(otherVersionOf(french, BookLanguage.french, found), (item: english, language: BookLanguage.english));
      expect(otherVersionOf(english, BookLanguage.english, found), (item: french, language: BookLanguage.french));
      expect(otherVersionOf(french, BookLanguage.french, [...others, french]), isNull);
    });

    test('without language tags', () {
      final untagged = folder('Solo Leveling');
      expect(otherVersionOf(untagged, null, [untagged, english])?.language, BookLanguage.english);
      expect(otherVersionOf(english, BookLanguage.english, [untagged, english])?.language, BookLanguage.french);
      expect(otherVersionOf(untagged, null, [untagged, folder('solo leveling')]), isNull);
    });
  });
}
