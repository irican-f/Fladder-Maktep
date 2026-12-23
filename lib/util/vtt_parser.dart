/// One timed WebVTT cue, its text already stripped of tags.
class VttCue {
  const VttCue({required this.start, required this.end, required this.text});

  final Duration start;
  final Duration end;
  final String text;

  @override
  String toString() => 'VttCue($start -> $end: $text)';
}

final _timestamp = RegExp(r'^(?:(\d+):)?(\d{1,2}):(\d{2})[.,](\d{3})$');

Duration? _parseTimestamp(String value) {
  final trimmed = value.trim();
  // Fast manual parse for standard HH:MM:SS.mmm or MM:SS.mmm timestamps (zero RegExp/Match allocs).
  final len = trimmed.length;
  if (len >= 9 && len <= 12) {
    final sepIdx = len - 4;
    final sep = trimmed.codeUnitAt(sepIdx);
    if (sep == 46 || sep == 44) {
      // '.' or ','
      final colon2 = len - 7;
      if (trimmed.codeUnitAt(colon2) == 58) {
        final ms = _parseDigits(trimmed, sepIdx + 1, len);
        final sec = _parseDigits(trimmed, colon2 + 1, sepIdx);
        if (ms >= 0 && sec >= 0) {
          if (len == 9 || (len == 8)) {
            final min = _parseDigits(trimmed, 0, colon2);
            if (min >= 0) return Duration(minutes: min, seconds: sec, milliseconds: ms);
          } else {
            final colon1 = colon2 - 3;
            if (colon1 > 0 && trimmed.codeUnitAt(colon1) == 58) {
              final min = _parseDigits(trimmed, colon1 + 1, colon2);
              final hrs = _parseDigits(trimmed, 0, colon1);
              if (min >= 0 && hrs >= 0) {
                return Duration(hours: hrs, minutes: min, seconds: sec, milliseconds: ms);
              }
            } else if (colon1 == -1) {
              final min = _parseDigits(trimmed, 0, colon2);
              if (min >= 0) return Duration(minutes: min, seconds: sec, milliseconds: ms);
            }
          }
        }
      }
    }
  }

  final match = _timestamp.firstMatch(trimmed);
  if (match == null) {
    return null;
  }
  return Duration(
    hours: int.parse(match.group(1) ?? '0'),
    minutes: int.parse(match.group(2)!),
    seconds: int.parse(match.group(3)!),
    milliseconds: int.parse(match.group(4)!),
  );
}

int _parseDigits(String s, int start, int end) {
  if (start >= end) return -1;
  var acc = 0;
  for (var i = start; i < end; i++) {
    final d = s.codeUnitAt(i) - 48;
    if (d < 0 || d > 9) return -1;
    acc = acc * 10 + d;
  }
  return acc;
}

/// Zero-RegExp single-pass VTT tag stripper & HTML entity decoder.
String _cleanText(String line) {
  final hasTag = line.contains('<');
  final hasAmp = line.contains('&');
  if (!hasTag && !hasAmp) return line.trim();

  final sb = StringBuffer();
  final len = line.length;
  var i = 0;
  while (i < len) {
    final c = line.codeUnitAt(i);
    if (c == 60 /* '<' */) {
      final close = line.indexOf('>', i + 1);
      if (close >= 0) {
        i = close + 1;
        continue;
      }
    } else if (c == 38 /* '&' */) {
      final semi = line.indexOf(';', i + 1);
      if (semi > i + 1 && semi - i <= 5) {
        final entityLen = semi - i + 1;
        String? replacement;
        if (entityLen == 4) {
          if (line.startsWith('&lt;', i)) {
            replacement = '<';
          } else if (line.startsWith('&gt;', i)) {
            replacement = '>';
          }
        } else if (entityLen == 5) {
          if (line.startsWith('&amp;', i)) {
            replacement = '&';
          } else if (line.startsWith('&lrm;', i)) {
            replacement = '\u200E';
          } else if (line.startsWith('&rlm;', i)) {
            replacement = '\u200F';
          }
        } else if (entityLen == 6 && line.startsWith('&nbsp;', i)) {
          replacement = '\u00A0';
        }
        if (replacement != null) {
          sb.write(replacement);
          i = semi + 1;
          continue;
        }
      }
    }
    sb.writeCharCode(c);
    i++;
  }
  return sb.toString().trim();
}

/// Single-pass WebVTT line scanner (zero RegExp splits, zero intermediate block/line lists).
/// Header, NOTE, STYLE and REGION blocks, cue identifiers and cue settings are dropped; malformed cues are skipped.
List<VttCue> parseVtt(String source) {
  final cues = <VttCue>[];
  final len = source.length;
  var pos = 0;
  var isSorted = true;
  Duration? prevStart;

  var skipBlock = false;
  var inBlock = false;
  Duration? cueStart;
  Duration? cueEnd;
  String? singleText;
  StringBuffer? multiText;

  void flushCue() {
    if (cueStart != null && cueEnd != null) {
      final text = multiText != null ? multiText!.toString() : (singleText ?? '');
      if (text.isNotEmpty) {
        if (prevStart != null && cueStart! < prevStart!) {
          isSorted = false;
        }
        prevStart = cueStart;
        cues.add(VttCue(start: cueStart!, end: cueEnd!, text: text));
      }
    }
    cueStart = null;
    cueEnd = null;
    singleText = null;
    multiText = null;
    skipBlock = false;
    inBlock = false;
  }

  while (pos < len) {
    // Find end of current line supporting \n, \r\n, and \r.
    var lineEnd = pos;
    while (lineEnd < len) {
      final cu = source.codeUnitAt(lineEnd);
      if (cu == 10 || cu == 13) break;
      lineEnd++;
    }
    final nextPos = (lineEnd < len && source.codeUnitAt(lineEnd) == 13 && lineEnd + 1 < len && source.codeUnitAt(lineEnd + 1) == 10)
        ? lineEnd + 2
        : lineEnd + 1;

    // Trim leading/trailing ASCII spaces/tabs to detect blank lines quickly.
    var trimStart = pos;
    while (trimStart < lineEnd) {
      final cu = source.codeUnitAt(trimStart);
      if (cu != 32 && cu != 9) break;
      trimStart++;
    }
    if (trimStart == lineEnd) {
      // Blank line terminates current block/cue.
      if (inBlock) flushCue();
      pos = nextPos;
      continue;
    }

    if (skipBlock) {
      pos = nextPos;
      continue;
    }

    final line = source.substring(pos, lineEnd);
    if (!inBlock) {
      inBlock = true;
      final firstChar = source.codeUnitAt(trimStart);
      if ((firstChar == 78 /* N */ && source.startsWith('NOTE', trimStart)) ||
          (firstChar == 83 /* S */ && source.startsWith('STYLE', trimStart)) ||
          (firstChar == 82 /* R */ && source.startsWith('REGION', trimStart))) {
        skipBlock = true;
        pos = nextPos;
        continue;
      }
    }

    if (cueStart == null) {
      final arrowIdx = line.indexOf('-->');
      if (arrowIdx >= 0) {
        final startStr = line.substring(0, arrowIdx);
        var endStart = arrowIdx + 3;
        while (endStart < line.length) {
          final cu = line.codeUnitAt(endStart);
          if (cu != 32 && cu != 9) break;
          endStart++;
        }
        var endEnd = endStart;
        while (endEnd < line.length) {
          final cu = line.codeUnitAt(endEnd);
          if (cu == 32 || cu == 9) break;
          endEnd++;
        }
        final start = _parseTimestamp(startStr);
        final end = _parseTimestamp(line.substring(endStart, endEnd));
        if (start != null && end != null && end >= start) {
          cueStart = start;
          cueEnd = end;
        } else {
          skipBlock = true;
        }
      }
    } else {
      final cleaned = _cleanText(line);
      if (cleaned.isNotEmpty) {
        if (singleText == null && multiText == null) {
          singleText = cleaned;
        } else {
          multiText ??= StringBuffer(singleText!);
          singleText = null;
          multiText!.write('\n');
          multiText!.write(cleaned);
        }
      }
    }

    pos = nextPos;
  }

  if (inBlock) flushCue();

  if (!isSorted) {
    cues.sort((a, b) => a.start.compareTo(b.start));
  }
  return cues;
}

/// Lazily caches monotonic prefix-max `end` timestamps per cue list (weak-referenced via [Expando])
/// so [vttTextAt] runs in O(log N) while remaining 100% exact even for arbitrarily overlapping cues.
final Expando<_VttIndex> _vttIndexCache = Expando<_VttIndex>('vttIndex');

class _VttIndex {
  _VttIndex(this.length, this.prefixMaxEnd);
  final int length;
  final List<int> prefixMaxEnd;
}

_VttIndex _indexFor(List<VttCue> cues) {
  final cached = _vttIndexCache[cues];
  if (cached != null && cached.length == cues.length) {
    return cached;
  }
  final maxEnd = List<int>.filled(cues.length, 0);
  var runningMax = -1;
  for (var i = 0; i < cues.length; i++) {
    final endUs = cues[i].end.inMicroseconds;
    if (endUs > runningMax) runningMax = endUs;
    maxEnd[i] = runningMax;
  }
  final built = _VttIndex(cues.length, maxEnd);
  _vttIndexCache[cues] = built;
  return built;
}

/// Text of every cue showing at [position] (start inclusive, end exclusive), joined by line breaks; empty if none.
String vttTextAt(List<VttCue> cues, Duration position) {
  final len = cues.length;
  if (len == 0) return '';

  final posUs = position.inMicroseconds;

  // 1. Binary search for `hi`: first index with cue.start > position.
  var lo = 0;
  var hi = len;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (cues[mid].start.inMicroseconds <= posUs) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  final upper = lo;
  if (upper == 0) return '';

  // 2. Binary search for `lower`: first index in [0, upper) with prefixMaxEnd > position.
  final prefixMaxEnd = _indexFor(cues).prefixMaxEnd;
  lo = 0;
  hi = upper;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (prefixMaxEnd[mid] <= posUs) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  final lower = lo;
  if (lower >= upper) return '';

  // Fast zero-allocation path for single active cue (99%+ of movie playback ticks).
  if (lower + 1 == upper) {
    final cue = cues[lower];
    return posUs < cue.end.inMicroseconds ? cue.text : '';
  }

  String? first;
  StringBuffer? sb;
  for (var i = lower; i < upper; i++) {
    final cue = cues[i];
    if (posUs < cue.end.inMicroseconds) {
      if (first == null) {
        first = cue.text;
      } else {
        sb ??= StringBuffer(first);
        sb.write('\n');
        sb.write(cue.text);
      }
    }
  }
  if (sb != null) return sb.toString();
  return first ?? '';
}
