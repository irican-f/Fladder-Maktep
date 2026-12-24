/// When the pages far from the one on screen are loaded too. Unmetered: not on mobile data.
enum WholeBook { always, unmetered, never }

/// How the pages of a book come from the server while it is read. All of it can be changed.
class BookLoadingLimits {
  const BookLoadingLimits({
    this.ahead = 4,
    this.parallel = 3,
    this.wholeBook = WholeBook.unmetered,
    this.groupMb = 16,
    this.keepMb = 96,
    this.cacheMb = 600,
    this.retries = 3,
    this.firstRetrySeconds = 1,
    this.lastRetrySeconds = 15,
    this.stallSeconds = 30,
    this.screenStallSeconds = 5,
    this.deadAfterChangeSeconds = 1,
    this.shapesAsked = 8,
    this.shapesSeconds = 2,
  });

  /// Ordinary pages fetched before anything else after the one on screen; small pieces of a strip count for less.
  final int ahead;

  /// Requests at the same time.
  final int parallel;

  /// Whether the rest of the book comes in the background.
  final WholeBook wholeBook;

  /// Neighbouring pages come in one request up to this size: the server spends time on each request, and Jellyfin
  /// writes each one in its activity log. The pages of a request are shown one by one as they come.
  final int groupMb;

  /// Browser only, where pages are in memory: those far from the one on screen are dropped above this.
  final int keepMb;

  /// Not in a browser: pages of the last books kept on the device; 0 keeps none.
  final int cacheMb;

  /// Tries in a row before a page says that it can't be loaded. It is still tried now and then after that.
  final int retries;

  /// Wait after a failure: doubled each time from the first to the last.
  final int firstRetrySeconds;
  final int lastRetrySeconds;

  /// An answer that sends nothing for this long has failed.
  final int stallSeconds;

  /// The same for the page on screen: it then says so, and is asked for again on another connection. Each new try has
  /// three times longer, up to [stallSeconds], in case the server is only slow.
  final int screenStallSeconds;

  /// When the network changes, or the server is reached again, a request that brings nothing for this long is dropped.
  final int deadAfterChangeSeconds;

  /// Pages whose shape is asked for before a book without a type opens, to tell a webtoon.
  final int shapesAsked;

  /// Longest wait for them.
  final int shapesSeconds;

  BookLoadingLimits copyWith({
    int? ahead,
    int? parallel,
    WholeBook? wholeBook,
    int? groupMb,
    int? keepMb,
    int? cacheMb,
  }) => BookLoadingLimits.fromMap({
    ...toMap(),
    'ahead': ?ahead,
    'parallel': ?parallel,
    'wholeBook': ?wholeBook?.name,
    'groupMb': ?groupMb,
    'keepMb': ?keepMb,
    'cacheMb': ?cacheMb,
  });

  Map<String, dynamic> toMap() => {
    'ahead': ahead,
    'parallel': parallel,
    'wholeBook': wholeBook.name,
    'groupMb': groupMb,
    'keepMb': keepMb,
    'cacheMb': cacheMb,
    'retries': retries,
    'firstRetrySeconds': firstRetrySeconds,
    'lastRetrySeconds': lastRetrySeconds,
    'stallSeconds': stallSeconds,
    'screenStallSeconds': screenStallSeconds,
    'deadAfterChangeSeconds': deadAfterChangeSeconds,
    'shapesAsked': shapesAsked,
    'shapesSeconds': shapesSeconds,
  };

  factory BookLoadingLimits.fromMap(Map<String, dynamic>? map) {
    const usual = BookLoadingLimits();
    int number(String key, int usual, [int least = 0]) {
      final value = map?[key];
      return value is int && value >= least ? value : usual;
    }

    return BookLoadingLimits(
      ahead: number('ahead', usual.ahead),
      parallel: number('parallel', usual.parallel, 1),
      wholeBook: WholeBook.values.asNameMap()[map?['wholeBook']] ?? usual.wholeBook,
      groupMb: number('groupMb', usual.groupMb),
      keepMb: number('keepMb', usual.keepMb, 1),
      cacheMb: number('cacheMb', usual.cacheMb),
      retries: number('retries', usual.retries),
      firstRetrySeconds: number('firstRetrySeconds', usual.firstRetrySeconds, 1),
      lastRetrySeconds: number('lastRetrySeconds', usual.lastRetrySeconds, 1),
      stallSeconds: number('stallSeconds', usual.stallSeconds, 1),
      screenStallSeconds: number('screenStallSeconds', usual.screenStallSeconds, 1),
      deadAfterChangeSeconds: number('deadAfterChangeSeconds', usual.deadAfterChangeSeconds),
      shapesAsked: number('shapesAsked', usual.shapesAsked),
      shapesSeconds: number('shapesSeconds', usual.shapesSeconds),
    );
  }
}
