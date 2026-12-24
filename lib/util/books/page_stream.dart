import 'dart:async';
import 'dart:developer';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:http/http.dart' as http;

import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/archive_page.dart';
import 'package:fladder/util/books/book_ranges.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/zip_index.dart';

/// Where the pages of a book go once they came: files on the device, or memory in a browser.
abstract class PageStore {
  /// Pages already there from an earlier reading.
  Map<int, ArchivePage> get kept;

  /// Null when there is as much room as needed.
  int? get room;

  /// Unpacks and checks a page; `length` is what came out of its zip. Fails with [BadPageException] when the page itself
  /// can't be read, with [BookFailure.noSpace] when the device is full, and otherwise when writing failed.
  Future<({ArchivePage content, int length})> put(int page, Uint8List packed, int method, int limit);

  /// Whether the system took back what [put] gave.
  bool isLost(ArchivePage content);

  void drop(int page, ArchivePage content);

  Future<void> dispose();
}

/// A page that comes when it is needed. Until then its size is the usual one of the book.
class StreamedPage extends ArchivePage with ChangeNotifier {
  StreamedPage(this._stream, this.entry) : super(width: 0, height: 0);

  final PageStream _stream;
  final ZipEntry entry;
  ArchivePage? _content;

  /// Kept when the content is dropped.
  PixelSize? _size;
  PageDamage _damage = PageDamage.none;

  /// What came out of the zip the last time; what the index says before.
  late int _length = entry.size;
  bool _wasCounted = false;

  /// Requests given up because they went silent while the page was on screen.
  int _hurries = 0;
  int _attempts = 0;
  DateTime? _notBefore;

  bool get _isMissing => _content == null && _damage != PageDamage.unreadable;

  @override
  double get width => (_size?.width ?? unknownPageSize.width).toDouble();

  @override
  double get height => _size?.height.toDouble() ?? unknownPageSize.width * _stream._usualAspect;

  @override
  PageDamage get damage => _damage;

  @override
  bool get isSized => _size != null;

  @override
  PageArrival get arrival => !_isMissing
      ? PageArrival.there
      : _stream._isComing(this)
      ? PageArrival.awaited
      : _hurries > 0 || math.max(_attempts, _stream._failures) > _stream.limits.retries
      ? PageArrival.failed
      : PageArrival.awaited;

  @override
  Listenable get changes => this;

  @override
  void retry() => _stream.retry();

  @override
  ImageProvider get source => _content!.source;

  @override
  ImageProvider strip(int tile) => _content!.strip(tile);

  @override
  ImageProvider? get preview => _content?.preview;

  @override
  void prepare() => _content?.prepare();

  void _changed() => notifyListeners();
}

/// One request, for pages that follow each other in the file.
class _Group {
  _Group(this.left);

  /// Ranks of the pages still to come.
  final List<int> left;
  final Completer<void> abort = Completer();

  /// Since something last came.
  final Stopwatch silence = Stopwatch()..start();

  /// Something came.
  bool isAlive = false;

  void stop() {
    if (!abort.isCompleted) {
      abort.complete();
    }
  }
}

/// Fetches the pages of a zip from the server in the order they are needed: the one on screen, those around it, then
/// the rest of the book. Ranks count from 0.
class PageStream {
  PageStream({
    required List<ZipEntry> entries,
    required this.ranges,
    required PageStore store,
    this.limits = const BookLoadingLimits(),
    this.onChanged,
    bool isMetered = false,
  }) : _store = store,
       _isMetered = isMetered,
       _room = store.room {
    pages = [for (final entry in entries) StreamedPage(this, entry)];
    store.kept.forEach((page, content) {
      if (page < pages.length) {
        _show(pages[page], content);
      }
    });
  }

  final BookRanges ranges;
  final BookLoadingLimits limits;

  /// The file was replaced on the server: nothing more is asked of this one.
  final VoidCallback? onChanged;
  final PageStore _store;
  late final List<StreamedPage> pages;

  int _current = 0;

  /// The last page seen on screen at the same time as the current one.
  int _last = 0;
  bool _isMetered;

  bool get _takesAll => switch (limits.wholeBook) {
    WholeBook.always => true,
    WholeBook.unmetered => !_isMetered,
    WholeBook.never => false,
  };

  /// Whether the user pays for what they load: mobile data.
  set isMetered(bool value) {
    if (value == _isMetered) {
      return;
    }
    _isMetered = value;
    if (!_takesAll) {
      final near = _near().toSet();
      for (final group in _running.where((group) => !group.left.every(near.contains)).toList()) {
        group.stop();
        _running.remove(group);
      }
    }
    _pump();
  }

  final List<_Group> _running = [];

  /// Failures since something last came, whatever the page: the network, more likely than the pages.
  int _failures = 0;
  DateTime? _pausedUntil;
  Timer? _wake;
  Timer? _settle;
  Timer? _hurry;

  /// Runs for a moment after each move to another page.
  Timer? _moved;
  bool _isStopped = false;
  bool _isPaused = false;
  Timer? _change;
  final _budget = UnpackBudget();

  /// Bytes to keep at most. Set later when the device gets full.
  int? _room;
  double _usualAspect = unknownPageSize.height / unknownPageSize.width;

  /// Keeps up with someone who goes through pages without reading them.
  static const _settling = Duration(milliseconds: 150);

  bool get isComplete => pages.every((page) => page.isSized);

  /// The user is at [page], and sees up to [last]. Can be called during a layout: nothing changes before the next event.
  void focus(int page, {int? last}) {
    final rank = page.clamp(0, pages.length - 1);
    final lastRank = (last ?? rank).clamp(rank, pages.length - 1);
    if (_isStopped || _moved != null && rank == _current && lastRank == _last) {
      return;
    }
    _last = lastRank;
    if (rank == _current && _moved != null) {
      if (!(_settle?.isActive ?? false)) {
        _settle = Timer(Duration.zero, _pump);
      }
      return;
    }
    final isQuick = _moved?.isActive ?? false;
    _moved?.cancel();
    _moved = Timer(_settling, () {});
    _current = rank;
    _settle?.cancel();
    _settle = Timer(isQuick ? _settling : Duration.zero, _pump);
  }

  /// The app is hidden: nothing more is asked for until [resume], whatever happens to the network.
  void pause() => _isPaused = true;

  void resume() {
    _isPaused = false;
    retry();
  }

  bool _isComing(StreamedPage page) =>
      _running.any((group) => group.isAlive && group.left.any((rank) => identical(pages[rank], page)));

  /// The network changed or may be back, or the user asks, or comes back to the app. What is under way may never end: a
  /// request from another network doesn't fail, it stays silent.
  void retry() {
    if (_isStopped) {
      return;
    }
    final limit = Duration(seconds: limits.deadAfterChangeSeconds);
    _giveUp(_running.where((group) => group.silence.elapsed >= limit));
    // The others still have to show that they live.
    final doubtful = [..._running];
    _change?.cancel();
    _change = Timer(limit, () {
      _giveUp(doubtful.where((group) => group.silence.elapsed >= limit));
      _pump();
    });
    for (final page in pages) {
      if (page._content case final content? when _store.isLost(content)) {
        page
          .._content = null
          .._changed();
      }
    }
    _failures = 0;
    _pausedUntil = null;
    for (final page in pages.where((page) => page._isMissing && page._attempts + page._hurries > 0)) {
      page
        .._attempts = 0
        .._hurries = 0
        .._notBefore = null;
    }
    _tellMissing();
    _pump();
  }

  void _giveUp(Iterable<_Group> silent) {
    // What comes is not read while a page is written.
    for (final group in silent.where((group) => !_storing.containsKey(group.left.firstOrNull)).toList()) {
      group.stop();
      _running.remove(group);
    }
  }

  /// Asks for the shape of a few pages all over the book, without the pages. Gives those that are known, after
  /// [BookLoadingLimits.shapesSeconds] at the latest: the book waits for them.
  Future<List<BookPage>> look() async {
    final count = math.min(limits.shapesAsked, pages.length);
    final asked = [for (var i = 0; i < count; i++) pages[(i + 0.5) * pages.length ~/ count]];
    var isOver = false;
    await Future.wait([
      for (var line = 0; line < limits.parallel; line++)
        () async {
          for (var i = line; i < asked.length && !isOver; i += limits.parallel) {
            await _measure(asked[i]);
          }
        }(),
    ]).timeout(Duration(seconds: limits.shapesSeconds), onTimeout: () => const []);
    isOver = true;
    for (final group in _looking) {
      group.stop();
    }
    return asked.where((page) => page.isSized).toList();
  }

  /// Far enough for a photo's own thumbnail and colours, which come before the size.
  static const _headLength = 32 * 1024;

  Future<void> _measure(StreamedPage page) async {
    if (page.isSized || _isStopped) {
      return;
    }
    final entry = page.entry;
    final group = _Group([]);
    _looking.add(group);
    try {
      final end = math.min(entry.end, entry.start + _headLength);
      final head = await ranges.bytes(entry.start, end, group.abort);
      final size = readSizeInHead(unpackStart(head, entry));
      if (size != null && !page.isSized && !_isStopped) {
        page._size = size;
        _learnAspect();
        page._changed();
      }
    } catch (e) {
      // The page itself will tell.
      log('Unable to read the shape of a page: $e');
    } finally {
      _looking.remove(group);
    }
  }

  final List<_Group> _looking = [];

  /// Ends every request at once. The pages already there stay readable.
  void stop() {
    _isStopped = true;
    _wake?.cancel();
    _settle?.cancel();
    _hurry?.cancel();
    _change?.cancel();
    _moved?.cancel();
    for (final group in [..._running, ..._looking]) {
      group.stop();
    }
    _running.clear();
    ranges.close();
  }

  Future<void> dispose() async {
    stop();
    await Future.wait([for (final storing in _storing.values) storing.then((_) {}, onError: (_) {})]);
    await _store.dispose();
  }

  /// The pages on screen, those after them, the one before. Small pieces of a strip don't count for a whole page.
  List<int> _near() {
    final near = [_current];
    var height = 0.0;
    for (var rank = _current + 1; rank < pages.length; rank++) {
      if (rank > _last &&
          near.length > limits.ahead &&
          height >= limits.ahead * unknownPageSize.height / unknownPageSize.width) {
        break;
      }
      near.add(rank);
      height += pages[rank].aspect;
    }
    if (_current > 0) {
      near.add(_current - 1);
    }
    return near;
  }

  /// All that is worth having, the most urgent first: up to the end, then back to the start, within [_room].
  List<int> _wanted(List<int> near) {
    if (!_takesAll) {
      return near;
    }
    final room = _room;
    var used = near.fold(0, (sum, rank) => sum + pages[rank].entry.size);
    bool fits(int rank, double share) {
      used += pages[rank].entry.size;
      return room == null || used <= room * share;
    }

    final wanted = [...near];
    final taken = near.toSet();
    // Part of a limited room is for going back.
    for (var rank = _current + 1; rank < pages.length; rank++) {
      if (!taken.contains(rank)) {
        if (!fits(rank, 0.7)) {
          used -= pages[rank].entry.size;
          break;
        }
        wanted.add(rank);
      }
    }
    for (var rank = _current - 2; rank >= 0 && fits(rank, 1); rank--) {
      wanted.add(rank);
    }
    return wanted;
  }

  void _pump() {
    if (_isStopped || _isPaused) {
      return;
    }
    _ask();
    _hurryScreen();
  }

  /// The page on screen doesn't wait as long as the others for an answer that went silent.
  void _hurryScreen() {
    _hurry?.cancel();
    final page = pages[_current];
    final group = _running.where((group) => group.left.contains(_current)).firstOrNull;
    final seconds = limits.screenStallSeconds * math.pow(3, math.min(page._hurries, 10)).toInt();
    if (group == null || _isPaused || _storing.containsKey(group.left.first) || seconds > limits.stallSeconds) {
      return;
    }
    final left = Duration(seconds: seconds) - group.silence.elapsed;
    if (left > Duration.zero) {
      _hurry = Timer(left, _hurryScreen);
      return;
    }
    log('Page ${_current + 1} is asked for again');
    page._hurries++;
    group.stop();
    _running.remove(group);
    page._changed();
    _pump();
  }

  void _ask() {
    final near = _near();
    final wanted = _wanted(near);
    _dropFar(wanted.toSet());
    // While pages go by, the timer comes back here.
    if (_settle?.isActive ?? false) {
      return;
    }
    final now = DateTime.now();
    if (_pausedUntil?.isAfter(now) ?? false) {
      _wakeAt(_pausedUntil!);
      return;
    }

    final current = pages[_current];
    if (current._isMissing && !_storing.containsKey(_current)) {
      final nearby = near.toSet();
      // Requests that bring the page on screen last, or nothing around it, only slow it down.
      final useless = _running.where((group) {
        final before = group.left.takeWhile((rank) => rank != _current);
        return before.length == group.left.length ? !group.left.any(nearby.contains) : !before.every(nearby.contains);
      }).toList();
      for (final group in useless) {
        group.stop();
        _running.remove(group);
      }
    }

    final coming = {for (final group in _running) ...group.left, ..._storing.keys};
    bool isFree(int rank) => pages[rank]._isMissing && !coming.contains(rank);
    final free = <int>[];
    DateTime? next;
    for (final rank in wanted.where(isFree)) {
      final notBefore = pages[rank]._notBefore;
      if (notBefore == null || !notBefore.isAfter(now)) {
        free.add(rank);
      } else if (next == null || notBefore.isBefore(next)) {
        next = notBefore;
      }
    }
    if (next != null) {
      _wakeAt(next);
    }
    if (current._isMissing) {
      // Until the page on screen is there, the whole line is for it.
      if (coming.contains(_current)) {
        return;
      }
      if (free.firstOrNull == _current && _running.length >= limits.parallel) {
        _running.removeLast().stop();
      }
    }
    final allowed = free.toSet();
    // After a failure, one request finds out whether the rest can go on.
    final lines = _failures > 0 ? 1 : limits.parallel;
    for (final rank in free) {
      if (_running.length >= lines) {
        break;
      }
      if (!allowed.contains(rank)) {
        continue;
      }
      // Pages come in the order of the file: with others before it, the one just before the screen would come last.
      final group = rank == _current - 1 ? _Group([rank]) : _groupFrom(rank, allowed);
      allowed.removeAll(group.left);
      _running.add(group);
      unawaited(_fetch(group));
      if (current._isMissing) {
        break;
      }
    }
  }

  void _wakeAt(DateTime time) {
    _wake?.cancel();
    final wait = time.difference(DateTime.now());
    _wake = Timer(wait.isNegative ? Duration.zero : wait, _pump);
  }

  /// [rank] and the pages next to it in the file, away from the page on screen.
  _Group _groupFrom(int rank, Set<int> allowed) {
    final step = rank < _current ? -1 : 1;
    final most = limits.groupMb * 1024 * 1024;
    final group = [rank];
    var length = pages[rank].entry.length;
    for (var next = rank + step; allowed.contains(next); next += step) {
      final (before, after) = step > 0 ? (next - step, next) : (next, next - step);
      final gap = pages[after].entry.start - pages[before].entry.end;
      length += pages[next].entry.length + gap;
      // Something small can be between two pages.
      if (gap < 0 || gap > 0xFFFF || length > most) {
        break;
      }
      group.add(next);
    }
    return _Group(step > 0 ? group : group.reversed.toList());
  }

  Future<void> _fetch(_Group group) async {
    try {
      var at = pages[group.left.first].entry.start;
      Uint8List? bytes;
      var filled = 0;
      final content = await ranges.open(at, pages[group.left.last].entry.end, group.abort);
      await for (final chunk in content) {
        group.silence.reset();
        if (!group.isAlive) {
          final failed = [
            for (final rank in group.left)
              if (pages[rank].arrival == PageArrival.failed) pages[rank],
          ];
          group.isAlive = true;
          for (final page in failed) {
            page._changed();
          }
        }
        var from = 0;
        while (from < chunk.length && group.left.isNotEmpty) {
          final rank = group.left.first;
          final entry = pages[rank].entry;
          if (at < entry.start) {
            final skipped = math.min(entry.start - at, chunk.length - from);
            at += skipped;
            from += skipped;
            continue;
          }
          bytes ??= Uint8List(entry.length);
          final taken = math.min(entry.length - filled, chunk.length - from);
          bytes.setRange(filled, filled + taken, chunk, from);
          filled += taken;
          from += taken;
          at += taken;
          if (filled == entry.length) {
            final whole = bytes;
            bytes = null;
            filled = 0;
            await _arrived(rank, whole);
            if (group.abort.isCompleted) {
              return;
            }
            group.left.remove(rank);
            group.silence.reset();
            _pump();
          }
        }
        // To its end otherwise, which leaves the connection ready for the next request.
        if (from < chunk.length) {
          break;
        }
      }
      if (group.left.isNotEmpty) {
        throw const FormatException('Cut before the end');
      }
    } catch (e) {
      group.stop();
      // Given up for a more urgent one.
      if (_isStopped || !_running.contains(group)) {
        return;
      }
      if (e is BookFileChanged) {
        log('The book was replaced on the server');
        stop();
        onChanged?.call();
        return;
      }
      log('Unable to load a page: $e');
      _failed(group.left.first);
    } finally {
      _running.remove(group);
    }
    _pump();
  }

  final Map<int, Future<void>> _storing = {};

  Future<void> _arrived(int rank, Uint8List bytes) {
    final storing = _storing[rank] ?? _keep(rank, bytes);
    _storing[rank] = storing;
    return storing.whenComplete(() => _storing.remove(rank));
  }

  Future<void> _keep(int rank, Uint8List bytes) async {
    final page = pages[rank];
    final packed = packedBytes(bytes, page.entry);
    final length = page._length;
    final left = _budget.book + (page._wasCounted ? length : 0);
    final limit = math.min(page.entry.size, math.min(_budget.page, left));
    try {
      if (packed == null) {
        throw const BadPageException();
      }
      final put = await _store.put(rank, packed, page.entry.method, limit);
      page
        .._wasCounted = true
        .._length = put.length;
      _budget.book = left - put.length;
      _show(page, put.content);
    } on BookOpenException {
      // No space. Room is made with the pages far away, and the rest of the book waits for its turn.
      _room = math.max(1, _held * 3 ~/ 4);
      rethrow;
    } on BadPageException {
      log('Page ${rank + 1} is damaged');
      page
        .._size ??= unknownPageSize
        .._damage = PageDamage.unreadable;
    }
    page
      .._attempts = 0
      .._hurries = 0
      .._notBefore = null;
    final wasFailing = _failures > limits.retries;
    _failures = 0;
    _pausedUntil = null;
    if (!_isStopped) {
      page._changed();
      if (wasFailing) {
        _tellMissing();
      }
    }
  }

  void _show(StreamedPage page, ArchivePage content) {
    page
      .._content = content.damage == PageDamage.unreadable ? null : content
      .._damage = content.damage
      .._size = (width: content.width.toInt(), height: content.height.toInt());
    _learnAspect();
  }

  /// Most pages of a book have one shape: the middle one of those known.
  void _learnAspect() {
    final known = [
      for (final page in pages)
        if (page.isSized && page._damage == PageDamage.none) page.aspect,
    ]..sort();
    if (known.isNotEmpty) {
      _usualAspect = known[known.length ~/ 2];
    }
  }

  void _failed(int rank) {
    Duration wait(int failures) {
      final doubled = limits.firstRetrySeconds * math.pow(2, math.min(failures - 1, 30));
      return Duration(seconds: math.min(doubled.toInt(), math.max(limits.firstRetrySeconds, limits.lastRetrySeconds)));
    }

    final now = DateTime.now();
    final page = pages[rank];
    page._notBefore = now.add(wait(++page._attempts));
    // Requests that end together are one failure.
    final isNew = !(_pausedUntil?.isAfter(now) ?? false);
    if (isNew) {
      _pausedUntil = now.add(wait(++_failures));
    }
    if (isNew && _failures > limits.retries) {
      _tellMissing();
    } else {
      page._changed();
    }
  }

  void _tellMissing() {
    for (final page in pages.where((page) => page._isMissing)) {
      page._changed();
    }
  }

  int get _held => pages.fold(0, (sum, page) => sum + (page._content == null ? 0 : page._length));

  /// Frees the pages furthest from the one on screen, down to [_room].
  void _dropFar(Set<int> wanted) {
    final room = _room;
    if (room == null) {
      return;
    }
    var held = _held;
    if (held <= room) {
      return;
    }
    final far = [
      for (final (rank, page) in pages.indexed)
        if (page._content != null && !wanted.contains(rank)) rank,
    ]..sort((a, b) => (b - _current).abs().compareTo((a - _current).abs()));
    for (final rank in far.takeWhile((_) => held > room)) {
      final page = pages[rank];
      final content = page._content!;
      page._content = null;
      held -= page._length;
      _store.drop(rank, content);
      page._changed();
    }
  }
}

/// The book behind [ranges], opened from its index alone, or null when it has to be read whole: [started] then holds the
/// answer that already brings it, if there is one.
Future<({BookSource? source, http.StreamedResponse? started})> openStreamed(
  BookRanges ranges, {
  required Completer<void> abort,
  required BookLoadingLimits limits,
  required Future<PageStore> Function() store,
  VoidCallback? onChanged,
  bool Function()? isMetered,
  bool isBrowser = kIsWeb,
}) async {
  const whole = (source: null, started: null);
  final http.StreamedResponse? response;
  try {
    response = isBrowser
        ? await _tailInBrowser(ranges, abort)
        : await ranges.send(abort.future, range: '-$zipTailLength');
  } on http.ClientException catch (e) {
    // An older browser asks a gateway for leave even for a plain range. The whole file needs none.
    if (!isBrowser || abort.isCompleted) rethrow;
    log('No ranges in this browser: $e');
    return whole;
  }
  if (response == null) {
    return whole;
  }
  if (response.statusCode != 206) {
    // No ranges here. A range that can't be is the one refusal that says nothing of the file.
    return response.statusCode == 416 ? whole : (source: null, started: response);
  }
  final builder = BytesBuilder();
  await for (final chunk in ranges.read(response)) {
    builder.add(chunk);
    if (builder.length > zipTailLength) {
      return whole;
    }
  }
  final tail = builder.takeBytes();
  final end = findZipEnd(tail, BookRanges.sizeIn(response));
  if (end == null || end.length > _longestIndex) {
    return whole;
  }
  ranges
    ..fileSize = end.fileSize
    ..modified = response.headers['last-modified'];
  final at = end.offset - (end.fileSize - tail.length);
  final index = at >= 0
      ? Uint8List.sublistView(tail, at, at + end.length)
      : await ranges.bytes(end.offset, end.offset + end.length, abort);
  final entries = readZipIndex(index, end);
  if (entries == null) {
    return whole;
  }
  final stream = PageStream(
    entries: entries,
    ranges: ranges,
    store: await store(),
    limits: limits,
    onChanged: onChanged,
    isMetered: isMetered?.call() ?? false,
  );
  return (
    source: BookSource(
      pages: stream.pages,
      names: [for (final entry in entries) entry.name],
      stream: stream,
      dispose: stream.dispose,
    ),
    started: null,
  );
}

/// The end of the file. A browser sends `bytes=a-b` to another address as it is, but asks the server's leave for
/// `bytes=-n`, which a gateway in front of it may not give. So the size is read first, from an answer that is dropped as
/// soon as it starts. Null when it is not said.
Future<http.StreamedResponse?> _tailInBrowser(BookRanges ranges, Completer<void> abort) async {
  final sizeKnown = Completer<void>();
  final response = await ranges.send(Future.any([abort.future, sizeKnown.future]), range: '0-');
  if (response.statusCode != 206) {
    return response;
  }
  final size = response.contentLength;
  sizeKnown.complete();
  response.stream.listen(null, onError: (_) {}).cancel().ignore();
  return size == null || size == 0
      ? null
      : ranges.send(abort.future, range: '${math.max(0, size - zipTailLength)}-${size - 1}');
}

/// Well above the index of [maxBookEntries] files.
const _longestIndex = 16 * 1024 * 1024;
