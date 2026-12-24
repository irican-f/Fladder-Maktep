import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/next_books.dart';
import 'package:fladder/util/books/reading_progress.dart';

/// "One Piece/One Piece T03", read on day [read] of January, or left at [page].
BookModel _book(String file, {int? read, int page = 0, String? tags, String? parent}) {
  final path = '/books/$file.cbz';
  final folder = file.contains('/') ? file.substring(0, file.lastIndexOf('/')) : 'root';
  return BookModel.fromBaseDto(
    BaseItemDto(
      id: file,
      name: file.split('/').last,
      type: BaseItemKind.book,
      path: path,
      parentId: parent ?? folder,
      tags: tags?.split(','),
      userData: UserItemDataDto(
        played: read != null,
        playbackPositionTicks: page * 10000,
        lastPlayedDate: read != null || page > 0 ? DateTime(2026, 1, read ?? 28) : null,
        key: file,
        itemId: file,
      ),
    ),
    null,
  );
}

List<BookModel> _series(String name, int count, {int read = 0, int day = 1}) => [
  for (var i = 1; i <= count; i++) _book('$name/$name T${'$i'.padLeft(2, '0')}', read: i <= read ? day : null),
];

void main() {
  List<String> next(List<BookModel> files, {Set<String> leftAside = const {}, Set<String> except = const {}}) =>
      nextBooks(files, rootId: 'root', leftAside: leftAside, except: except).map((e) => e.name).toList();

  test('the next tome of each series started, the last read series first', () {
    expect(
      next([
        ..._series('Bleach', 5, read: 2, day: 3),
        ..._series('Monster', 3),
        ..._series('One Piece', 9, read: 8, day: 9),
        ..._series('Dune', 2, read: 2, day: 12),
      ]),
      ['One Piece T09', 'Bleach T03'],
    );
  });

  test('not what is in Reprendre, nor a series that is only open there', () {
    final started = [_book('Bleach/Bleach T01', page: 4), _book('Bleach/Bleach T02')];
    expect(next(started), isEmpty);
    final both = [_book('Akira/Akira T01', read: 1), _book('Akira/Akira T02', page: 5), _book('Akira/Akira T03')];
    expect(next(both), isEmpty);
    expect(next(_series('Bleach', 5, read: 2), except: {'Bleach/Bleach T03'}), isEmpty);
  });

  test('overlaps and repaired chapters, as on the series page', () {
    final files = [
      _book('Solo/Solo T15', read: 5, tags: 'chapters:123-130'),
      _book('Solo/Solo T16', tags: 'chapters:120-130'),
      _book('Solo/Solo T18', tags: 'chapters:131-140'),
      _book('Rag/Rag T01', read: 4, tags: 'chapters:0-1,chapters:4-11'),
      _book('Rag/Rag Ch 0002'),
      _book('Rag/Rag T02', tags: 'chapters:12-20'),
    ];
    expect(next(files), ['Solo T18', 'Rag Ch 0002']);
    expect(next(files, leftAside: {'Rag/Rag Ch 0002'}), ['Solo T18', 'Rag T02']);
    for (final name in ['Solo', 'Rag']) {
      final series = files.where((e) => e.parentId == name).toList();
      expect(next(files), contains(ReadingProgress(series).resume.book!.name));
    }
  });

  test('two languages are two series; sub-folders belong to theirs, once', () {
    expect(
      next([
        ..._series('Frieren', 3, read: 1, day: 2),
        _book('Frieren (EN)/Frieren T01', read: 6),
        _book('Frieren (EN)/Frieren T02'),
        _book('Naruto/Naruto T01', read: 8),
        _book('Naruto/Chapitres/Naruto Ch 0010', read: 7),
        _book('Naruto/Naruto T02'),
      ]),
      ['Naruto T02', 'Frieren T02', 'Frieren T02'],
    );
  });

  test('a book alone in the library has nothing after it, a shelf keeps its series apart', () {
    expect(next([_book('Dune T01', read: 1), _book('Dune T02'), _book('Candide', read: 2)]), isEmpty);
    expect(
      next([_book('BD/Asterix T01', read: 3), _book('BD/Asterix T02'), _book('BD/Tintin T01'), _book('BD/Tintin T02')]),
      ['Asterix T02'],
    );
  });

  test('no more than the row holds, and quick with 10,000 files', () {
    final files = [for (var i = 0; i < 500; i++) ..._series('Serie $i', 20, read: 3, day: i % 27 + 1)];
    final watch = Stopwatch()..start();
    expect(nextBooks(files, limit: 16), hasLength(16));
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
  });
}
