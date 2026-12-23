import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/folder_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/util/books/series_folder.dart';

BookModel book(String path) => BookModel(
  name: path,
  id: path,
  path: '/data/books/$path',
  parentName: null,
  overview: const OverviewModel(),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: const UserData(),
  canDownload: false,
  canDelete: false,
);

void main() {
  List<String>? series(String folder, List<String> paths) =>
      seriesOfFolder('/data/books/$folder/', paths.map(book).toList())?.map((e) => e.id).toList();

  test('tomes, chapters and a guide of one series', () {
    const paths = ['One Piece/One Piece T01.cbz', 'One Piece/One Piece Ch 0002.cbz', 'One Piece/Guide.cbz'];
    expect(series('One Piece', paths), paths);
  });

  test('a folder with another name than its tomes', () {
    const paths = ['OP (Manga)/One Piece T01.cbz', 'OP (Manga)/One Piece T02.cbz'];
    expect(series('OP (Manga)', paths), paths);
  });

  test('novels without a number', () {
    const paths = ['Dune/Le Messie.epub', 'Dune/Les Enfants.epub'];
    expect(series('Dune', paths), paths);
  });

  test('chapters in a sub-folder join, another series does not', () {
    expect(
      series('One Piece', [
        'One Piece/One Piece T01.cbz',
        'One Piece/Chapitres/One Piece Ch 0100.cbz',
        'One Piece/Party/One Piece Party T01.cbz',
      ]),
      ['One Piece/One Piece T01.cbz', 'One Piece/Chapitres/One Piece Ch 0100.cbz'],
    );
  });

  test('a shelf is not a series', () {
    expect(series('Rayon', ['Rayon/Loose.cbz', 'Rayon/Alpha/Alpha T01.cbz', 'Rayon/Beta/Beta T01.cbz']), isNull);
    expect(series('Rayon', ['Rayon/Alpha T01.cbz', 'Rayon/Beta T01.cbz']), isNull);
    expect(series('Rayon', ['Rayon/Alpha T01.cbz', 'Rayon/Loose.cbz']), isNull);
    expect(series('Herbert', ['Herbert/Dune/Dune 1.epub', 'Herbert/Dune/Dune 2.epub']), isNull);
  });

  test('a search keeps the series rather than its files', () {
    FolderModel folder(String id) => FolderModel(
      items: const [],
      overview: const OverviewModel(),
      parentId: 'library',
      playlistId: null,
      images: null,
      childCount: null,
      primaryRatio: null,
      userData: const UserData(),
      name: id,
      id: id,
    );
    BookModel file(String path, String parent) {
      final it = book(path);
      return BookModel(
        name: it.name,
        id: it.id,
        path: it.path,
        parentName: null,
        overview: it.overview,
        parentId: parent,
        playlistId: null,
        images: null,
        childCount: null,
        primaryRatio: null,
        userData: it.userData,
        canDownload: false,
        canDelete: false,
      );
    }

    final found = seriesRatherThanFiles([
      folder('one'),
      file('One Piece/One Piece T01.cbz', 'one'),
      file('One Piece/One Piece Ch 0100.cbz', 'one'),
      file('One Punch.cbz', 'library'),
      file('Autre/Autre T01.cbz', 'other'),
    ]);
    expect(found.map((e) => e.id), ['one', 'One Punch.cbz', 'Autre/Autre T01.cbz']);
  });

  test('from a shelf, a book keeps the company of its own series only', () {
    final books = [
      'Rayon/Alpha T01.cbz',
      'Rayon/Alpha Ch 0009.cbz',
      'Rayon/Beta T01.cbz',
      'Rayon/Loose.cbz',
      'Rayon/Old/Alpha T01.cbz',
    ].map(book).toList();
    expect(seriesOnShelf(books[0], books).map((e) => e.id), ['Rayon/Alpha T01.cbz', 'Rayon/Alpha Ch 0009.cbz']);
    expect(seriesOnShelf(books[3], books).map((e) => e.id), ['Rayon/Loose.cbz']);
  });
}
