import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/wrappers/players/tv/tizen/avplay_mapping.dart';

AudioStreamModel _audio(int index, {bool external = false}) => AudioStreamModel(
  displayTitle: 'a$index',
  name: 'a$index',
  codec: 'aac',
  isDefault: false,
  isExternal: external,
  index: index,
  language: 'eng',
  channelLayout: '',
  sampleRate: null,
  channels: null,
  bitRate: null,
  bitDepth: null,
  profile: null,
  spatialFormat: null,
);

// Shape of webapis.avplay.getTotalTrackInfo() for an MKV with one video, two audio and one subtitle track, listed
// out of order; extra_info is a JSON string.
const _totalTrackInfo = '''
[
  {"index": 0, "type": "VIDEO", "extra_info": "{\\"fourCC\\":\\"H264\\",\\"Width\\":\\"1920\\",\\"Height\\":\\"1080\\"}"},
  {"index": 2, "type": "AUDIO", "extra_info": "{\\"language\\":\\"fre\\",\\"channels\\":\\"6\\",\\"fourCC\\":\\"AC3\\"}"},
  {"index": 1, "type": "AUDIO", "extra_info": "{\\"language\\":\\"eng\\",\\"channels\\":\\"2\\",\\"fourCC\\":\\"AAC\\"}"},
  {"index": 3, "type": "TEXT", "extra_info": "{\\"track_lang\\":\\"eng\\",\\"subtitle_type\\":\\"0\\"}"}
]
''';

void main() {
  final tracks = (jsonDecode(_totalTrackInfo) as List).cast<Map<String, dynamic>>().map(
    (track) => (index: track['index'] as int, type: track['type'] as String),
  );
  final audioIndexes = avPlayAudioIndexes(tracks);
  // Jellyfin numbers streams over the whole file: video 0, audio 1 and 2, subtitle 3, plus an external audio file.
  final streams = [_audio(1), _audio(2), _audio(9, external: true)];

  test('AUDIO entries are taken in index order', () {
    expect(audioIndexes, [1, 2]);
  });

  test('Jellyfin audio stream maps to the AVPlay track at the same position', () {
    expect(avPlayAudioIndexFor(streams[0], streams, audioIndexes), 1);
    expect(avPlayAudioIndexFor(streams[1], streams, audioIndexes), 2);
    expect(avPlayAudioIndexFor(streams[2], streams, audioIndexes), isNull);
  });

  test('a missing AVPlay track gives null instead of a wrong one', () {
    expect(avPlayAudioIndexFor(streams[1], streams, [1]), isNull);
  });

  test('current AVPlay audio maps back to the Jellyfin stream index', () {
    expect(streamIndexForAvPlayAudio(2, streams, audioIndexes), 2);
    expect(streamIndexForAvPlayAudio(1, streams, audioIndexes), 1);
    expect(streamIndexForAvPlayAudio(7, streams, audioIndexes), isNull);
  });

  test('BoxFit picks the display method', () {
    expect(avPlayDisplayMethod(BoxFit.contain), 'PLAYER_DISPLAY_MODE_LETTER_BOX');
    expect(avPlayDisplayMethod(BoxFit.cover), 'PLAYER_DISPLAY_MODE_FULL_SCREEN');
    expect(avPlayDisplayMethod(BoxFit.fill), 'PLAYER_DISPLAY_MODE_FULL_SCREEN');
  });

  test('display rect is scaled to 1920 wide', () {
    final rect = avPlayDisplayRect(const Rect.fromLTWH(10, 20, 960, 540), 960);
    expect(rect, (x: 20, y: 40, width: 1920, height: 1080));
  });
}
