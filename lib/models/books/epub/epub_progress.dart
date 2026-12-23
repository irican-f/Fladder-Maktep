import 'dart:async';
import 'dart:developer';

/// Decides when the server hears about the reading position.
class EpubProgress {
  /// Read stays read: nothing is reported for a book that was already finished, or read without leaving a trace.
  final bool isReread;
  final Future<void> Function(double fraction) savePosition;
  final Future<void> Function() markRead;

  EpubProgress({required this.isReread, required this.savePosition, required this.markRead});

  static const interval = Duration(seconds: 10);

  double? _unsaved;
  bool _finished = false;
  Timer? _timer;
  Future<void> _requests = Future.value();

  /// [fraction] of the whole book, 0 to 1.
  void moved(double fraction) {
    if (isReread || _finished) {
      return;
    }
    _unsaved = fraction;
    _timer ??= Timer(interval, flush);
  }

  /// The end was reached. Later moves are not reported: they would leave a position on a finished book.
  void finish() {
    if (isReread || _finished) {
      return;
    }
    _unsaved = 1;
    flush();
    _finished = true;
    _send(markRead);
  }

  /// Saves now what isn't yet, and completes when every request is over.
  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    final fraction = _unsaved;
    if (fraction != null) {
      _unsaved = null;
      _send(() async {
        try {
          await savePosition(fraction);
        } catch (_) {
          _unsaved ??= fraction;
          rethrow;
        }
      });
    }
    return _requests;
  }

  /// One at a time, in order: a late position must not follow the read mark.
  void _send(Future<void> Function() request) {
    _requests = _requests.then((_) => request()).catchError((Object e) => log('EPUB progress: $e'));
  }
}
