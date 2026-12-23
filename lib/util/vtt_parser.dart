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
final _tag = RegExp(r'<[^>]*>');
final _entityPattern = RegExp(r'&(?:amp|lt|gt|nbsp|lrm|rlm);');
final _blankLine = RegExp(r'\n[ \t]*\n');
final _whitespace = RegExp(r'\s+');
const _entities = {'&amp;': '&', '&lt;': '<', '&gt;': '>', '&nbsp;': '\u00A0', '&lrm;': '\u200E', '&rlm;': '\u200F'};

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

String _cleanText(String line) {
  var text = line.contains('<') ? line.replaceAll(_tag, '') : line;
  if (text.contains('&')) {
    text = text.replaceAllMapped(_entityPattern, (m) => _entities[m.group(0)!] ?? m.group(0)!);
  }
  return text.trim();
}

/// Parses a WebVTT file into cues sorted by start. Header, NOTE, STYLE and REGION blocks, cue identifiers and cue
/// settings are dropped; malformed cues are skipped.
List<VttCue> parseVtt(String source) {
  final cues = <VttCue>[];
  final normalized = source.contains('\r') ? source.replaceAll('\r\n', '\n').replaceAll('\r', '\n') : source;
  final blocks = normalized.split(_blankLine);
  var isSorted = true;
  Duration? prevStart;

  for (var b = 0; b < blocks.length; b++) {
    final block = blocks[b];
    if (!block.contains('-->')) continue;

    final rawLines = block.split('\n');
    final lines = <String>[];
    var timingIndex = -1;
    for (var i = 0; i < rawLines.length; i++) {
      final line = rawLines[i];
      if (line.trim().isEmpty) continue;
      if (timingIndex < 0 && line.contains('-->')) {
        timingIndex = lines.length;
      }
      lines.add(line);
    }
    if (timingIndex < 0) continue;

    final first = lines[0].trimLeft();
    if (first.startsWith('NOTE') || first.startsWith('STYLE') || first.startsWith('REGION')) {
      continue;
    }

    final timingLine = lines[timingIndex];
    final arrowIdx = timingLine.indexOf('-->');
    final startStr = timingLine.substring(0, arrowIdx);
    var endPart = timingLine.substring(arrowIdx + 3).trimLeft();
    final spaceIdx = endPart.indexOf(_whitespace);
    if (spaceIdx >= 0) {
      endPart = endPart.substring(0, spaceIdx);
    }

    final start = _parseTimestamp(startStr);
    final end = _parseTimestamp(endPart);
    if (start == null || end == null || end < start) {
      continue;
    }

    final textLineCount = lines.length - (timingIndex + 1);
    if (textLineCount <= 0) continue;

    String text;
    if (textLineCount == 1) {
      text = _cleanText(lines[timingIndex + 1]);
    } else {
      final sb = StringBuffer();
      for (var i = timingIndex + 1; i < lines.length; i++) {
        final cleaned = _cleanText(lines[i]);
        if (cleaned.isEmpty) continue;
        if (sb.isNotEmpty) sb.write('\n');
        sb.write(cleaned);
      }
      text = sb.toString();
    }
    if (text.isEmpty) continue;

    if (prevStart != null && start < prevStart) {
      isSorted = false;
    }
    prevStart = start;
    cues.add(VttCue(start: start, end: end, text: text));
  }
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
