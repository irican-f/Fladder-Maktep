import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/vtt_parser.dart';

void main() {
  const source =
      'WEBVTT - with a title\r\n'
      'Kind: captions\r\n'
      '\r\n'
      'NOTE a comment\r\n'
      'that spans 00:00:01.000 --> 00:00:02.000 lines\r\n'
      '\r\n'
      'STYLE\r\n'
      '::cue { color: red }\r\n'
      '\r\n'
      '1\r\n'
      '00:01.000 --> 00:02.500 align:start position:10%\r\n'
      '<v Roger>Hello</v> <i>there</i> &amp; welcome\r\n'
      '\r\n'
      'intro-2\r\n'
      '01:00:03.250 --> 01:00:05.000\r\n'
      'First line\r\n'
      '<b>Second line</b>\r\n'
      '\r\n'
      '00:00:04.000 --> 00:00:03.000\r\n'
      'ends before it starts\r\n'
      '\r\n'
      '00:00:06.000 --> 00:00:07.000\r\n'
      '<c.yellow></c>\r\n';

  final cues = parseVtt(source);

  test('keeps only real cues, skipping header, NOTE, STYLE, malformed and empty ones', () {
    expect(cues, hasLength(2));
  });

  test('parses timestamps with and without hours, ignoring cue settings', () {
    expect(cues[0].start, const Duration(seconds: 1));
    expect(cues[0].end, const Duration(seconds: 2, milliseconds: 500));
    expect(cues[1].start, const Duration(hours: 1, seconds: 3, milliseconds: 250));
    expect(cues[1].end, const Duration(hours: 1, seconds: 5));
  });

  test('strips tags, decodes entities and keeps multi-line text', () {
    expect(cues[0].text, 'Hello there & welcome');
    expect(cues[1].text, 'First line\nSecond line');
  });

  test('vttTextAt shows a cue from its start up to its end', () {
    expect(vttTextAt(cues, const Duration(milliseconds: 999)), isEmpty);
    expect(vttTextAt(cues, const Duration(seconds: 1)), 'Hello there & welcome');
    expect(vttTextAt(cues, const Duration(milliseconds: 2500)), isEmpty);
  });

  test('vttTextAt joins overlapping cues', () {
    final overlapping = parseVtt('WEBVTT\n\n00:00.000 --> 00:05.000\nA\n\n00:01.000 --> 00:02.000\nB\n');
    expect(vttTextAt(overlapping, const Duration(milliseconds: 1500)), 'A\nB');
  });
}
