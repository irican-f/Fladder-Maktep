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
      overview: OverviewModel(
        tags: [
          'Shonen',
          if (chapters != null)
            for (final range in chapters.split(',')) 'chapters:$range',
        ],
      ),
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

  group('a tome with a missing chapter', () {
    // T05 holds 51 to 62 without 60.
    List<BookModel> series({bool tome = false, bool ch59 = false, bool ch60 = false, bool ch63 = false}) => [
      book('T05', chapters: '51-59,61-62', read: tome),
      book('Ch 0059', read: ch59),
      book('Ch 0060', read: ch60),
      book('Ch 0063', read: ch63),
      book('Ch 0064'),
    ];

    test('the chapter on its own is not folded', () {
      final progress = ReadingProgress(series(tome: true));
      expect(names(progress.foldedChapters), ['Ch 0059']);
      expect(names(progress.repairedOf(progress.tomes.single)), ['Ch 0060']);
      expect(names(progress.chapters), ['Ch 0063', 'Ch 0064']);
      expect(progress.isRead(progress.repairedOf(progress.tomes.single).single), isFalse);
      expect(progress.lastChapterRead.toString(), 'chapter 62');
    });

    test('Reprendre: the missing chapter after the tome, then what follows', () {
      expectResume(series(tome: true), ResumeKind.next, 'Ch 0060');
      expectResume(series(tome: true, ch60: true), ResumeKind.next, 'Ch 0063');
      // Left aside: not asked for again.
      expectResume(series(tome: true, ch63: true), ResumeKind.next, 'Ch 0064');
      expectResume(series(ch59: true), ResumeKind.next, 'Ch 0060');
      expectResume(series(ch59: true, ch60: true), ResumeKind.next, 'T05', 61);
      expectResume([book('T05', chapters: '51-59,61-62'), book('Ch 0059', read: true)], ResumeKind.next, 'T05', 61);
      expectResume([book('T05', chapters: '51-59,61-62', read: true)], ResumeKind.upToDate);
    });

    test('next and previous, on a first reading and on a second one', () {
      String? next(List<BookModel> books, int from) => ReadingProgress(books).next(books[from])?.name;
      String? previous(List<BookModel> books, int from) => ReadingProgress(books).previous(books[from])?.name;
      expect(next(series(), 0), 'Ch 0060');
      expect(next(series(tome: true), 2), 'Ch 0063');
      expect(next(series(), 2), 'T05');
      final again = series(tome: true, ch59: true, ch60: true, ch63: true);
      expect(next(again, 0), 'Ch 0063');
      expect(next(again, 2), 'Ch 0063');
      expect(previous(again, 3), 'T05');
      expect(previous([again[0], again[2]], 1), 'T05');
    });

    test('read once each chapter it holds is read', () {
      List<BookModel> books(int last) => [
        book('T01', chapters: '0-1,3-4'),
        for (final number in [0, 1, 3, 4].take(last)) book('Ch 000$number', read: true),
      ];
      expect(ReadingProgress(books(4)).isRead(books(4).first), isTrue);
      expect(ReadingProgress(books(3)).isRead(books(3).first), isFalse);
    });
  });

  group('tomes of two editions overlap', () {
    const chapters = ['144-156', '157-168', '169-179', '151-160', '161-170', '171-180', '181-190'];
    List<BookModel> tomes(Set<int> read) => [
      for (final (index, range) in chapters.indexed)
        book('T${index + 13}', chapters: range, read: read.contains(index + 13)),
    ];
    String? next(Set<int> read, int from) {
      final books = tomes(read);
      return ReadingProgress(books).next(books[from - 13])?.name;
    }

    test('after T15 comes T18, from chapter 180', () {
      expectResume(tomes({13, 14, 15}), ResumeKind.next, 'T18', 180);
      expect(next({13, 14, 15}, 15), 'T18');
      // The one being finished isn't marked yet.
      expect(next({13, 14}, 15), 'T18');
    });

    test('what was read in the other edition is read', () {
      final books = tomes({13, 14, 15});
      final progress = ReadingProgress(books);
      expect(
        [
          for (final tome in books)
            if (progress.isRead(tome)) tome.name,
        ],
        ['T13', 'T14', 'T15', 'T16', 'T17'],
      );
    });

    test('"À jour" is reached, by one edition or the other', () {
      expectResume(tomes({13, 14, 15, 18}), ResumeKind.next, 'T19');
      expectResume(tomes({13, 14, 15, 18, 19}), ResumeKind.upToDate);
      expect(next({13, 14, 15, 18}, 19), isNull);
      expectResume(tomes({13, 16, 17}), ResumeKind.next, 'T15', 171);
      expectResume(tomes({13, 16, 17, 18, 19}), ResumeKind.upToDate);
    });
  });

  group('repaired chapters, with the numbers of Solo Leveling Ragnarok', () {
    // Damaged in the tomes, and stored beside them: 1 to 3 (T01), 39 and 40 (T04), 48 and 49 (T05).
    List<BookModel> series({
      Set<int> read = const {},
      Set<int> tomes = const {},
      int t01 = 0,
      int? t01Day,
      int? day,
    }) => [
      book('T01', chapters: '0-0,4-11', read: tomes.contains(1), position: t01, day: t01Day),
      book('T02', chapters: '12-23', read: tomes.contains(2)),
      book('T03', chapters: '24-35', read: tomes.contains(3)),
      book('T04', chapters: '36-38,41-47', read: tomes.contains(4)),
      book('T05', chapters: '50-53', read: tomes.contains(5)),
      for (final number in [1, 2, 3, 39, 40, 48, 49])
        book('Ch ${'$number'.padLeft(4, '0')}', read: read.contains(number), day: read.contains(number) ? day : null),
    ];
    BookModel of(List<BookModel> books, String name) => books.firstWhere((e) => e.name == name);
    String? next(List<BookModel> books, String name, {Set<String> leftAside = const {}}) =>
        ReadingProgress(books, leftAside: leftAside).next(of(books, name))?.name;

    test('each under its tome, none at the end of the list', () {
      final books = series();
      final progress = ReadingProgress(books);
      expect(names(progress.repairedOf(of(books, 'T01'))), ['Ch 0001', 'Ch 0002', 'Ch 0003']);
      expect(names(progress.repairedOf(of(books, 'T04'))), ['Ch 0039', 'Ch 0040']);
      expect(names(progress.repairedOf(of(books, 'T05'))), ['Ch 0048', 'Ch 0049']);
      expect(names(progress.repairedOf(of(books, 'T02'))), isEmpty);
      expect(progress.chapters, isEmpty);
      expect(progress.foldedChapters, isEmpty);
      expect(progress.tomeOf(of(books, 'Ch 0048'))?.name, 'T05');
    });

    test('chapters between two tomes that do not follow each other are ordinary ones', () {
      final progress = ReadingProgress([
        book('T01', chapters: '1-8'),
        book('T05', chapters: '36-44'),
        book('Ch 0009'),
        book('Ch 0045'),
      ]);
      expect(names(progress.chapters), ['Ch 0009', 'Ch 0045']);
    });

    test('on the way: one after the other, then back into the tome', () {
      final books = series(t01: 6, t01Day: 1);
      expect(next(books, 'Ch 0001'), 'Ch 0002');
      expect(next(books, 'Ch 0003'), 'T01');
      expect(next(books, 'Ch 0001', leftAside: {'Ch 0002.cbz'}), 'T01');
      expect(next(series(), 'Ch 0048'), 'Ch 0049');
      expect(next(series(), 'Ch 0049'), 'T05');
    });

    test('Reprendre: the tome after the chapters, then T02 once it is finished', () {
      expectResume(series(), ResumeKind.next, 'T01');
      expectResume(series(t01: 6, t01Day: 1, read: {1, 2, 3}, day: 2), ResumeKind.unfinished, 'T01');
      expectResume(series(tomes: {1}, read: {1, 2, 3}, day: 2), ResumeKind.next, 'T02');
      expect(next(series(tomes: {1}, read: {1, 2, 3}), 'T01'), 'T02');
      expect(ReadingProgress(series(tomes: {1}, read: {1, 2, 3})).lastChapterRead?.number, 11);
    });

    test('a tome read without them: proposed once', () {
      final books = series(tomes: {1});
      expectResume(books, ResumeKind.next, 'Ch 0001');
      final left = {'Ch 0001.cbz', 'Ch 0002.cbz', 'Ch 0003.cbz'};
      expect(ReadingProgress(books, leftAside: left).resume.book?.name, 'T02');
      expect(next(books, 'T01', leftAside: left), 'T02');
      expectResume(series(tomes: {1, 2}), ResumeKind.next, 'T03');
    });

    test('chapters cut from the start of a tome come before it', () {
      expectResume(series(tomes: {1, 2, 3, 4}, read: {1, 2, 3, 39, 40}), ResumeKind.next, 'Ch 0048');
      expectResume(series(tomes: {1, 2, 3, 4}, read: {1, 2, 3, 39, 40, 48}), ResumeKind.next, 'Ch 0049');
      expectResume(series(tomes: {1, 2, 3, 4}, read: {1, 2, 3, 39, 40, 48, 49}), ResumeKind.next, 'T05');
      expectResume(series(tomes: {1, 2, 3, 4, 5}, read: {1, 2, 3, 39, 40, 48, 49}), ResumeKind.upToDate);
    });
  });
}
