import 'package:collection/collection.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';

enum ResumeKind {
  /// [ResumeTarget.book] was left unfinished: open it at its position.
  unfinished,

  /// [ResumeTarget.book] comes next: open it at the start.
  next,

  /// Tomes without chapter ranges are all read and chapters are left: only the user knows where to go on.
  chooseChapter,

  /// Nothing left to read after the last book read.
  upToDate,
}

/// What "Reprendre" does.
class ResumeTarget {
  final ResumeKind kind;
  final BookModel? book;

  /// Set when the chapters of the tome [book] were partly read already: where the user goes on inside it.
  final int? fromChapter;

  const ResumeTarget.unfinished(BookModel this.book) : kind = ResumeKind.unfinished, fromChapter = null;
  const ResumeTarget.next(BookModel this.book, {this.fromChapter}) : kind = ResumeKind.next;
  const ResumeTarget.chooseChapter() : kind = ResumeKind.chooseChapter, book = null, fromChapter = null;
  const ResumeTarget.upToDate() : kind = ResumeKind.upToDate, book = null, fromChapter = null;
}

/// Where the user is in a book series, from Jellyfin's played flags, positions and dates, plus the chapter ranges of
/// the tomes when known.
///
/// Points in the series are in tenths of a chapter: chapter 43 ends at 430, a tome holding chapters 36 to 44 ends at
/// 449, since chapter 44.5 belongs to it.
class ReadingProgress {
  ReadingProgress(this._source, {this.leftAside = const {}});

  final List<BookModel> _source;

  /// Repaired chapters, by id, that the user chose not to read.
  final Set<String> leftAside;

  // Parsed once: the getters read the file name and the tags on every call, and a series can hold a thousand files.
  late final Map<String, BookUnit> _units = {for (final book in _source) book.id: book.unit};
  late final Map<String, ChapterRanges?> _ranges = {for (final book in _source) book.id: book.chapterRanges};

  BookUnit _unit(BookModel book) => _units[book.id] ?? book.unit;
  ChapterRanges? _range(BookModel book) => _ranges[book.id];

  /// Unnumbered books by name, then tomes and chapters by number.
  late final List<BookModel> books = _source.sorted((a, b) {
    final byUnit = _unit(a).compareTo(_unit(b));
    return byUnit != 0 ? byUnit : compareAsciiLowerCaseNatural(a.name, b.name);
  });

  List<BookModel> _ofKind(BookUnitKind kind) => books.where((e) => _unit(e).kind == kind).toList();

  late final List<BookModel> unnumbered = _ofKind(BookUnitKind.unnumbered);
  late final List<BookModel> tomes = _ofKind(BookUnitKind.tome);
  late final List<BookModel> _allChapters = _ofKind(BookUnitKind.chapter);

  /// Chapters fully held by a tome on the server; the one in progress stays visible.
  late final List<BookModel> foldedChapters = _allChapters
      .where((chapter) => !isUnfinished(chapter) && tomes.any((e) => _covers(e, chapter)))
      .toList();

  /// Those with a place of their own in the list: neither folded, nor under their tome.
  late final List<BookModel> chapters = _allChapters
      .whereNot({...foldedChapters, ..._repaired.values.flattened}.contains)
      .toList();

  /// Chapters that JellyBot stored beside a tome because the tome's own pages of them are damaged, by tome id. They are
  /// left out of its ranges: either between two of them, or in a gap just before it, when the tome before it is there.
  late final Map<String, List<BookModel>> _repaired = _findRepaired();

  Map<String, List<BookModel>> _findRepaired() {
    final found = <String, List<BookModel>>{};
    for (final chapter in _allChapters) {
      final unit = _unit(chapter);
      if (tomes.any((tome) => _covers(tome, chapter))) {
        continue;
      }
      final tome = tomes.firstWhereOrNull((tome) {
        final range = _range(tome);
        if (range == null) {
          return false;
        }
        if (range.lacks(unit)) {
          return true;
        }
        final number = _unit(tome).number;
        final before = number <= 1 ? -1 : _rangeOfTome(number - 1)?.last;
        return before != null && unit.number > before && unit.number < range.first;
      });
      if (tome != null) {
        (found[tome.id] ??= []).add(chapter);
      }
    }
    return found;
  }

  ChapterRanges? _rangeOfTome(int number) =>
      tomes.where((tome) => _unit(tome).number == number).map(_range).nonNulls.firstOrNull;

  List<BookModel> repairedOf(BookModel tome) => _repaired[tome.id] ?? const [];

  /// The tome [chapter] was repaired for.
  BookModel? tomeOf(BookModel chapter) =>
      tomes.firstWhereOrNull((tome) => repairedOf(tome).any((other) => other.id == chapter.id));

  /// Still to be offered.
  bool isOffered(BookModel chapter) => !isRead(chapter) && !leftAside.contains(chapter.id);

  static bool isUnfinished(BookModel book) => !book.userData.played && book.userData.playbackPositionTicks > 0;

  bool _covers(BookModel tome, BookModel chapter) => _range(tome)?.contains(_unit(chapter)) ?? false;

  static int? _end(ChapterRanges? range) => range == null ? null : range.last * 10 + 9;

  late final Set<BookUnit> _playedUnits = {
    for (final book in [...tomes, ..._allChapters])
      if (book.userData.played) _unit(book),
  };

  late final List<ChapterRanges> _playedRanges = [
    for (final tome in tomes)
      if (tome.userData.played) ?_range(tome),
  ];

  bool _isChapterRead(int number) =>
      _playedUnits.contains(BookUnit.chapter(number)) || _playedRanges.any((e) => e.partOf(number) != null);

  /// Marked read, or its content was read in other files: a duplicate, the tome holding this chapter, or, for a tome,
  /// every chapter of it, as files or in tomes of another edition.
  bool isRead(BookModel book) {
    if (book.userData.played || _playedUnits.contains(_unit(book))) {
      return true;
    }
    final range = _range(book);
    if (_unit(book).kind == BookUnitKind.tome && range != null) {
      return range.parts.every((part) {
        for (var number = part.first; number <= part.last; number++) {
          if (!_isChapterRead(number)) {
            return false;
          }
        }
        return true;
      });
    }
    return tomes.any((e) => e.userData.played && _covers(e, book));
  }

  late final BookModel? _furthestTome = tomes.lastWhereOrNull((e) => e.userData.played);
  late final BookModel? _furthestChapter = _allChapters.lastWhereOrNull((e) => e.userData.played);

  /// How far the known chapters go; null when no known chapter was read.
  late final int? _readUntil = [
    if (_furthestChapter != null) _unit(_furthestChapter).tenths,
    for (final tome in tomes)
      if (tome.userData.played) ?_end(_range(tome)),
  ].maxOrNull;

  late final bool _furthestTomeHasNoRange = _furthestTome != null && _range(_furthestTome) == null;

  /// Highest chapter read. When the furthest tome read has no range it can't be compared with chapters: only chapters
  /// read as files count, and [lastTomeRead] is set too.
  late final BookUnit? lastChapterRead = [
    if (_furthestChapter != null) _unit(_furthestChapter),
    if (!_furthestTomeHasNoRange)
      for (final tome in tomes)
        if (_range(tome) case final range? when tome.userData.played) BookUnit.chapter(range.last),
  ].sorted((a, b) => a.compareTo(b)).lastOrNull;

  /// Number of the furthest tome read, only when its chapters are unknown.
  late final int? lastTomeRead = _furthestTomeHasNoRange ? _furthestTome?.unit.number : null;

  /// The first rule that applies wins; the numbers are those of the design.
  late final ResumeTarget resume = _resume();

  static BookModel? _lastOpened(Iterable<BookModel> books) =>
      books.sortedBy((e) => e.userData.lastPlayed ?? DateTime(0)).lastOrNull;

  ResumeTarget _resume() {
    // 1. The unfinished book opened most recently, unless another one was finished since: it was left aside.
    final unfinished = _lastOpened(books.where(isUnfinished));
    if (unfinished == null) {
      return _goOn();
    }
    final openedAt = unfinished.userData.lastPlayed;
    final finishedAt = _lastOpened(books.where((e) => e.userData.played))?.userData.lastPlayed;
    if (openedAt == null || finishedAt == null || !finishedAt.isAfter(openedAt)) {
      return ResumeTarget.unfinished(unfinished);
    }
    final target = _goOn();
    return switch (target.book) {
      final book? when isUnfinished(book) => ResumeTarget.unfinished(book),
      // Nothing follows: the book left aside is all there is to read.
      _ when target.kind == ResumeKind.upToDate => ResumeTarget.unfinished(unfinished),
      _ => target,
    };
  }

  /// From the furthest point read, whatever was left unfinished.
  ResumeTarget _goOn() {
    final numbered = [...tomes, ..._allChapters];
    if (numbered.isEmpty) {
      return _orUpToDate(unnumbered.firstWhereOrNull((e) => !e.userData.played));
    }

    final furthestTome = _furthestTome;
    if (furthestTome != null && _furthestTomeHasNoRange) {
      final lastFinished = _lastOpened(numbered.where((e) => e.userData.played))!;
      // 3. The user went on with chapters.
      if (_unit(lastFinished).kind == BookUnitKind.chapter) {
        final next = _allChapters.firstWhereOrNull(
          (e) => _unit(e).tenths > _unit(_furthestChapter!).tenths && !isRead(e),
        );
        if (next != null) {
          return ResumeTarget.next(next);
        }
      }
      // 4. The next tome, or a chapter that only the user can choose.
      final tome = _tomeAfter(furthestTome);
      if (tome != null) {
        return ResumeTarget.next(tome, fromChapter: _startedInside(tome, _readUntil));
      }
      final afterChapters = _unit(lastFinished).kind == BookUnitKind.chapter;
      return !afterChapters && _allChapters.any((e) => !isRead(e))
          ? const ResumeTarget.chooseChapter()
          : const ResumeTarget.upToDate();
    }

    // 2. What follows the last chapter read.
    final readUntil = _readUntil;
    if (readUntil != null) {
      final endsWithTome = furthestTome != null && _end(_range(furthestTome)) == readUntil;
      final next =
          (endsWithTome ? _lackedBy(furthestTome) : null) ??
          _after(readUntil, tome: endsWithTome ? furthestTome : null);
      return next == null
          ? const ResumeTarget.upToDate()
          : ResumeTarget.next(next, fromChapter: _startedInside(next, readUntil));
    }

    // 5. Nothing started.
    return ResumeTarget.next(numbered.first);
  }

  static ResumeTarget _orUpToDate(BookModel? book) =>
      book == null ? const ResumeTarget.upToDate() : ResumeTarget.next(book);

  /// The next chapter number to read in [tome] when the ones before it, in the same tome, were read.
  int? _startedInside(BookModel tome, int? readUntil) {
    final range = _range(tome);
    if (range == null || readUntil == null) {
      return null;
    }
    final next = range.firstFrom(readUntil ~/ 10 + 1);
    return next != null && next > range.first ? next : null;
  }

  /// The first chapter that [tome] has a hole for, still to be offered: proposed right after it, when the user went
  /// through the tome without it.
  BookModel? _lackedBy(BookModel tome) =>
      _allChapters.firstWhereOrNull((e) => (_range(tome)?.lacks(_unit(e)) ?? false) && isOffered(e));

  /// The next tome by number.
  BookModel? _tomeAfter(BookModel tome, {bool skipRead = true}) =>
      tomes.firstWhereOrNull((e) => _unit(e).tenths > _unit(tome).tenths && !(skipRead && isRead(e)));

  /// The book holding what follows [end]: a chapter file before a tome. [tome] is the tome that ends there, if any.
  /// [chapter] is the file that ends there: a tome read before it, which has a hole for it, doesn't come back.
  BookModel? _after(int end, {BookModel? tome, BookModel? chapter, bool skipRead = true}) {
    final nextNumber = end ~/ 10 + 1;
    final candidates = <(int, BookModel)>[
      for (final chapter in _allChapters)
        if (_unit(chapter).tenths > end && !(skipRead && !isOffered(chapter))) (_unit(chapter).tenths, chapter),
      for (final other in tomes)
        if (_range(other)?.firstFrom(nextNumber) case final first?
            when !(skipRead && isRead(other)) &&
                !(chapter != null && other.userData.played && _range(other)!.lacks(_unit(chapter))))
          (first * 10, other),
    ];
    mergeSort(candidates, compare: (a, b) => a.$1.compareTo(b.$1));
    final (start, next) = candidates.firstOrNull ?? (null, null);
    if (tome == null || start != null && start <= nextNumber * 10) {
      return next;
    }
    // Chapters are missing after [tome]. A following tome without a range most likely holds them.
    final following = _tomeAfter(tome, skipRead: skipRead);
    return following != null && _range(following) == null ? following : next;
  }

  /// The book to open after [book]. On a first reading, what was read already is skipped.
  BookModel? next(BookModel book) {
    final index = books.indexOf(book);
    if (index == -1) {
      return null;
    }
    final current = books[index];
    final unit = _unit(current);
    final range = _range(current);
    final skipRead = !current.userData.played;
    if (unit.kind == BookUnitKind.unnumbered) {
      return books.elementAtOrNull(index + 1);
    }
    if (unit.kind == BookUnitKind.tome && range == null) {
      return _tomeAfter(current, skipRead: skipRead);
    }
    final isTome = unit.kind == BookUnitKind.tome;
    // A repaired chapter read on the way: the one right after it, else back into the tome.
    if (tomeOf(current) case final tome? when !isTome && !tome.userData.played) {
      final following = BookUnit.chapter(unit.number + 1);
      return repairedOf(tome).firstWhereOrNull((e) => _unit(e) == following && (!skipRead || isOffered(e))) ?? tome;
    }
    if (isTome) {
      final lacked = _lackedBy(current);
      if (lacked != null) {
        return lacked;
      }
    }
    var end = isTome ? _end(range)! : unit.tenths;
    if (skipRead) {
      end = _skipRead(end);
    }
    return _after(end, tome: isTome ? current : null, chapter: isTome ? null : current, skipRead: skipRead);
  }

  /// True after a tome without a range when only chapters are left: one of them follows, but which one is unknown.
  bool chooseNext(BookModel book) {
    final index = books.indexOf(book);
    if (index == -1) {
      return false;
    }
    final current = books[index];
    return _unit(current).kind == BookUnitKind.tome &&
        _range(current) == null &&
        next(current) == null &&
        _allChapters.any((e) => !isRead(e));
  }

  /// Moves [end] over the chapters read right after it.
  int _skipRead(int end) {
    while (true) {
      final number = end ~/ 10 + 1;
      final part = tomes.where((e) => e.userData.played).map((e) => _range(e)?.partOf(number)).nonNulls.firstOrNull;
      if (part != null) {
        end = part.last * 10 + 9;
      } else if (_playedUnits.contains(BookUnit.chapter(number))) {
        end = number * 10;
      } else {
        return end;
      }
    }
  }

  /// The book before [book], read or not.
  BookModel? previous(BookModel book) {
    final index = books.indexOf(book);
    if (index == -1) {
      return null;
    }
    final current = books[index];
    final unit = _unit(current);
    final tomeBefore = tomes.lastWhereOrNull((e) => _unit(e).tenths < unit.tenths);
    return switch (unit.kind) {
      BookUnitKind.unnumbered => index == 0 ? null : books[index - 1],
      BookUnitKind.tome =>
        tomeBefore ?? _before((_range(current)?.first ?? 0) * 10, tomes: false) ?? unnumbered.lastOrNull,
      BookUnitKind.chapter => _before(unit.tenths) ?? (tomes.isEmpty ? unnumbered.lastOrNull : null),
    };
  }

  /// The book ending closest before [start]: a chapter file before a tome.
  BookModel? _before(int start, {bool tomes = true}) {
    final candidates = <(int, BookModel)>[
      if (tomes)
        for (final tome in this.tomes)
          // A tome holding [start] too ends, for this purpose, at the chapter before it.
          if (_range(tome)?.lastUpTo((start - 1) ~/ 10) case final last?) (last * 10, tome),
      for (final chapter in _allChapters)
        if (_unit(chapter).tenths < start) (_unit(chapter).tenths, chapter),
    ];
    mergeSort(candidates, compare: (a, b) => a.$1.compareTo(b.$1));
    return candidates.lastOrNull?.$2;
  }
}
