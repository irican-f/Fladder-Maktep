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
const _entities = {'&amp;': '&', '&lt;': '<', '&gt;': '>', '&nbsp;': ' ', '&lrm;': '‎', '&rlm;': '‏'};

Duration? _parseTimestamp(String value) {
  final match = _timestamp.firstMatch(value.trim());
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

String _cleanText(String line) {
  var text = line.replaceAll(_tag, '');
  _entities.forEach((entity, value) => text = text.replaceAll(entity, value));
  return text.trim();
}

/// Parses a WebVTT file into cues sorted by start. Header, NOTE, STYLE and REGION blocks, cue identifiers and cue
/// settings are dropped; malformed cues are skipped.
List<VttCue> parseVtt(String source) {
  final cues = <VttCue>[];
  final blocks = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split(RegExp(r'\n[ \t]*\n'));
  for (final block in blocks) {
    final lines = block.split('\n').where((line) => line.trim().isNotEmpty).toList();
    final timingIndex = lines.indexWhere((line) => line.contains('-->'));
    if (timingIndex < 0) {
      continue;
    }
    final first = lines.first.trimLeft();
    if (first.startsWith('NOTE') || first.startsWith('STYLE') || first.startsWith('REGION')) {
      continue;
    }
    final timing = lines[timingIndex].split('-->');
    final start = _parseTimestamp(timing[0]);
    final end = _parseTimestamp(timing[1].trim().split(RegExp(r'\s+')).first);
    if (start == null || end == null || end < start) {
      continue;
    }
    final text = lines.skip(timingIndex + 1).map(_cleanText).where((line) => line.isNotEmpty).join('\n');
    if (text.isEmpty) {
      continue;
    }
    cues.add(VttCue(start: start, end: end, text: text));
  }
  cues.sort((a, b) => a.start.compareTo(b.start));
  return cues;
}

/// Text of every cue showing at [position] (start inclusive, end exclusive), joined by line breaks; empty if none.
// ponytail: linear scan, fine for a film's few thousand cues per position tick; binary search if it ever shows.
String vttTextAt(List<VttCue> cues, Duration position) =>
    cues.where((cue) => cue.start <= position && position < cue.end).map((cue) => cue.text).join('\n');
