import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/util/books/reading_progress.dart';

/// `T05` or `Ch 0045` makes a numbered file, anything else an unnumbered one. [day] is when it was last opened.
BookModel book(String unit, {String? chapters, bool read = false, int position = 0, int? day, String ext = 'cbz'}) =>
    BookModel(
      name: unit,
      id: '$unit.$ext',
      path: '/data/books/One Piece/One Piece $unit.$ext',
      parentName: null,
      overview: OverviewModel(tags: ['Shonen', if (chapters != null) 'chapters:$chapters']),
      parentId: null,
      playlistId: null,
      images: null,
      childCount: null,
      primaryRatio: null,
      userData: UserData(
        played: read,
        playbackPositionTicks: position * 10000,
        lastPlayed: day == null ? null : DateTime(2026, 1, day),
      ),
      canDownload: false,
      canDelete: false,
    );

List<String> names(Iterable<BookModel> books) => books.map((e) => e.name).toList();

void main() {
  void expectResume(List<BookModel> books, ResumeKind kind, [String? name, int? fromChapter]) {
    final resume = ReadingProgress(books).resume;
    expect((resume.kind, resume.book?.name, resume.fromChapter), (kind, name, fromChapter));
  }

  group('sections', () {
    test('numeric order, files with no marker first in name order', () {
      final progress = ReadingProgress([
        book('T10'),
        book('Ch 0100'),
        book('Ch 0043.5'),
        book('T2'),
        book('Guide 10'),
        book('Ch 0043'),
        book('Guide 2'),
      ]);
      expect(names(progress.books), ['Guide 2', 'Guide 10', 'T2', 'T10', 'Ch 0043', 'Ch 0043.5', 'Ch 0100']);
      expect(names(progress.unnumbered), ['Guide 2', 'Guide 10']);
      expect(names(progress.tomes), ['T2', 'T10']);
      expect(names(progress.chapters), ['Ch 0043', 'Ch 0043.5', 'Ch 0100']);
    });

    test('chapters held by a tome are folded, except the one in progress', () {
      final progress = ReadingProgress([
        book('T05', chapters: '36-44'),
        book('T06'),
        book('Ch 0036'),
        book('Ch 0040', position: 3),
        book('Ch 0044.5'),
        book('Ch 0045'),
      ]);
      expect(names(progress.foldedChapters), ['Ch 0036', 'Ch 0044.5']);
      expect(names(progress.chapters), ['Ch 0040', 'Ch 0045']);
    });

    test('content read in another file counts as read', () {
      final progress = ReadingProgress([
        book('T01', chapters: '1-2', read: true),
        book('T02', chapters: '3-4'),
        book('T03', chapters: '5-6'),
        book('Ch 0001'),
        book('Ch 0003', read: true),
        book('Ch 0004', read: true),
        book('Ch 0005', read: true),
        book('Ch 0005', ext: 'pdf'),
      ]);
      expect(progress.books.where((e) => !progress.isRead(e)).map((e) => e.name), ['T03']);
    });
  });

  group('last read', () {
    test('highest of the chapters and the tomes with a range', () {
      expect(
        ReadingProgress([
          book('T05', chapters: '36-44', read: true),
          book('Ch 0045', read: true),
        ]).lastChapterRead?.numberLabel,
        '45',
      );
      final byTome = ReadingProgress([book('T05', chapters: '36-44', read: true), book('Ch 0010', read: true)]);
      expect(byTome.lastChapterRead?.numberLabel, '44');
      expect(byTome.lastTomeRead, isNull);
    });

    test('furthest tome without a range: the tome, and the last chapter read as a file', () {
      final progress = ReadingProgress([
        book('T04', chapters: '27-35', read: true),
        book('T05', read: true),
        book('Ch 0020', read: true),
      ]);
      expect(progress.lastTomeRead, 5);
      expect(progress.lastChapterRead?.numberLabel, '20');
      expect(ReadingProgress([book('T05', read: true)]).lastChapterRead, isNull);
    });

    test('nothing read', () {
      final progress = ReadingProgress([book('T05', chapters: '36-44')]);
      expect(progress.lastChapterRead, isNull);
      expect(progress.lastTomeRead, isNull);
    });
  });

  group('rule 1, unfinished book', () {
    test('the one opened most recently', () {
      expectResume(
        [book('T01', read: true, day: 1), book('T02', position: 12, day: 3), book('Ch 0045', position: 2, day: 5)],
        ResumeKind.unfinished,
        'Ch 0045',
      );
    });

    test('a finished book with a position left does not count', () {
      expectResume([book('T01', read: true, position: 5, day: 9), book('T02')], ResumeKind.next, 'T02');
    });
  });

  group('rule 1, a book left aside', () {
    test('another one finished since: from the furthest point read', () {
      expectResume(
        [
          book('T01', position: 3, day: 1),
          book('T02', read: true, day: 2),
          book('T03', read: true, day: 3),
          book('T04'),
        ],
        ResumeKind.next,
        'T04',
      );
      expectResume(
        [
          book('T01', chapters: '1-8', position: 3, day: 1),
          book('T02', chapters: '9-17', read: true, day: 2),
          book('Ch 0018'),
        ],
        ResumeKind.next,
        'Ch 0018',
      );
    });

    test('opened again after that: it is what the user reads', () {
      expectResume([book('T01', position: 3, day: 5), book('T02', read: true, day: 2)], ResumeKind.unfinished, 'T01');
    });

    test('the next book was started too: at its position', () {
      expectResume(
        [
          book('T01', position: 3, day: 1),
          book('T02', read: true, day: 4),
          book('T03', position: 5, day: 2),
          book('T04'),
        ],
        ResumeKind.unfinished,
        'T03',
      );
    });

    test('nothing else to read', () {
      expectResume([book('T01', position: 3, day: 1), book('T02', read: true, day: 2)], ResumeKind.unfinished, 'T01');
    });

    test('without dates, the unfinished one', () {
      expectResume(
        [book('T01', position: 3), book('T02', read: true, day: 2), book('T03')],
        ResumeKind.unfinished,
        'T01',
      );
      expectResume(
        [book('T01', position: 3, day: 1), book('T02', read: true), book('T03')],
        ResumeKind.unfinished,
        'T01',
      );
    });
  });

  group('rule 2, last chapter known', () {
    test('the chapter file that follows, before the tome holding it', () {
      expectResume(
        [
          book('T05', chapters: '36-44', read: true),
          book('T06', chapters: '45-53'),
          book('Ch 0045', read: true),
          book('Ch 0046'),
        ],
        ResumeKind.next,
        'Ch 0046',
      );
    });

    test('else the tome holding the next chapter, from there', () {
      expectResume(
        [
          book('T05', chapters: '36-44', read: true),
          book('T06', chapters: '45-53'),
          book('Ch 0045', read: true),
          book('Ch 0054'),
        ],
        ResumeKind.next,
        'T06',
        46,
      );
    });

    test('no note when the tome starts right after', () {
      expectResume(
        [book('T05', chapters: '36-44', read: true), book('T06', chapters: '45-53')],
        ResumeKind.next,
        'T06',
      );
    });

    test('from the last tome to the first chapter not covered', () {
      expectResume(
        [book('T06', chapters: '45-53', read: true), book('Ch 0050'), book('Ch 0053.5'), book('Ch 0054')],
        ResumeKind.next,
        'Ch 0054',
      );
    });

    test('decimal chapter', () {
      expectResume([book('Ch 0043', read: true), book('Ch 0043.5'), book('Ch 0044')], ResumeKind.next, 'Ch 0043.5');
    });

    test('a following tome without a range comes before distant chapters', () {
      expectResume([book('T05', chapters: '36-44', read: true), book('T06'), book('Ch 0060')], ResumeKind.next, 'T06');
    });

    test('missing chapters: the nearest book after them', () {
      expectResume([book('Ch 0043', read: true), book('Ch 0047'), book('Ch 0048')], ResumeKind.next, 'Ch 0047');
    });

    test('nothing after: up to date', () {
      expectResume([
        book('T05', chapters: '36-44', read: true),
        book('Ch 0044'),
        book('Ch 0045', read: true),
      ], ResumeKind.upToDate);
    });
  });

  group('furthest tome without a range', () {
    test('rule 3, a chapter finished last: the next chapter file', () {
      expectResume(
        [book('T05', read: true, day: 1), book('T06'), book('Ch 0045', read: true, day: 2), book('Ch 0046')],
        ResumeKind.next,
        'Ch 0046',
      );
    });

    test('rule 4, a tome finished last: the next tome', () {
      expectResume(
        [book('T05', read: true, day: 2), book('T06'), book('Ch 0045', read: true, day: 1), book('Ch 0046')],
        ResumeKind.next,
        'T06',
      );
    });

    test('rule 4, no tome left: the user chooses the chapter', () {
      expectResume([book('T05', read: true, day: 1), book('Ch 0045')], ResumeKind.chooseChapter);
    });

    test('everything read', () {
      expectResume([book('T05', read: true, day: 1), book('Ch 0045', read: true, day: 2)], ResumeKind.upToDate);
    });

    test('unread chapters held by a read tome leave nothing to choose', () {
      expectResume([
        book('T04', chapters: '27-35', read: true, day: 1),
        book('T05', read: true, day: 2),
        book('Ch 0030'),
      ], ResumeKind.upToDate);
    });
  });

  group('rule 5, nothing started', () {
    test('the first tome, else the first chapter', () {
      expectResume([book('T10'), book('T2'), book('Ch 0001')], ResumeKind.next, 'T2');
      expectResume([book('Ch 0010'), book('Ch 0002')], ResumeKind.next, 'Ch 0002');
      expectResume([book('Guide'), book('T01')], ResumeKind.next, 'T01');
    });

    test('books with no marker: the first unread one', () {
      expectResume([book('Dune 1', read: true), book('Dune 2')], ResumeKind.next, 'Dune 2');
      expectResume([book('Dune 1', read: true)], ResumeKind.upToDate);
    });

    test('no book at all', () => expectResume([], ResumeKind.upToDate));
  });

  group('next and previous', () {
    void expectAround(List<BookModel> books, String current, {String? previous, String? next}) {
      final progress = ReadingProgress(books);
      final target = books.firstWhere((e) => e.name == current);
      expect((progress.previous(target)?.name, progress.next(target)?.name), (previous, next));
    }

    test('ranges known: tomes then the chapters after them', () {
      final books = [
        book('T10', chapters: '10-12'),
        book('T02', chapters: '4-6'),
        book('Ch 0005'),
        book('Ch 0013'),
        book('Ch 0014'),
      ];
      expectAround(books, 'T02', next: 'T10');
      expectAround(books, 'T10', previous: 'T02', next: 'Ch 0013');
      expectAround(books, 'Ch 0013', previous: 'T10', next: 'Ch 0014');
      expectAround(books, 'Ch 0014', previous: 'Ch 0013');
    });

    test('ranges unknown: tomes and chapters are two separate lists', () {
      final books = [book('T01'), book('T02'), book('Ch 0020'), book('Ch 0021')];
      expectAround(books, 'T01', next: 'T02');
      expectAround(books, 'T02', previous: 'T01');
      expectAround(books, 'Ch 0020', next: 'Ch 0021');
      expectAround(books, 'Ch 0021', previous: 'Ch 0020');
    });

    test('a first reading skips what was read, a second one does not', () {
      List<BookModel> books({required bool reread}) => [
        book('T01', read: reread),
        book('T02', read: true),
        book('T03'),
      ];
      expectAround(books(reread: false), 'T01', next: 'T03');
      expectAround(books(reread: true), 'T01', next: 'T02');
    });

    test('after a tome, chapters already read are skipped', () {
      expectAround(
        [
          book('T05', chapters: '36-44'),
          book('T06', chapters: '45-53'),
          book('Ch 0045', read: true),
          book('Ch 0046', read: true),
          book('Ch 0047'),
        ],
        'T05',
        next: 'Ch 0047',
      );
    });

    test('books with no marker lead to the first numbered one', () {
      final books = [book('Prologue'), book('T01'), book('T02')];
      expectAround(books, 'Prologue', next: 'T01');
      expectAround(books, 'T01', previous: 'Prologue', next: 'T02');
    });

    test('after the last tome without a range, the user chooses among the chapters left', () {
      bool choose(List<BookModel> books, String name) =>
          ReadingProgress(books).chooseNext(books.firstWhere((e) => e.name == name));
      final books = [book('T01', chapters: '1-8'), book('T02'), book('Ch 0020'), book('Ch 0021')];
      expectAround(books, 'T02', previous: 'T01');
      expect(choose(books, 'T02'), isTrue);
      expect(choose(books, 'T01'), isFalse);
      expect(choose(books, 'Ch 0021'), isFalse);
      expect(choose([book('T02'), book('T03'), book('Ch 0020')], 'T02'), isFalse);
      expect(choose([book('T02'), book('Ch 0020', read: true)], 'T02'), isFalse);
      expect(ReadingProgress(books).chooseNext(book('T09')), isFalse);
    });

    test('a book from elsewhere has no neighbour', () {
      final progress = ReadingProgress([book('T01')]);
      expect(progress.next(book('T09')), isNull);
      expect(progress.previous(book('T09')), isNull);
    });
  });
}
