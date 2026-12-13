import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/wrappers/players/tv/webos/webos_audio_tracks.dart';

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

void main() {
  final streams = [_audio(1), _audio(2), _audio(5, external: true)];

  test('maps a stream to its position among the embedded audio streams', () {
    expect(webOsAudioTrackPosition(streams, streams[0], 2), 0);
    expect(webOsAudioTrackPosition(streams, streams[1], 2), 1);
  });

  test('external streams are never local', () {
    expect(webOsAudioTrackPosition(streams, streams[2], 2), isNull);
  });

  test('a track count that differs from the file means no local switch', () {
    expect(webOsAudioTrackPosition(streams, streams[1], 1), isNull);
    expect(webOsAudioTrackPosition(streams, streams[1], 3), isNull);
  });

  test('the "no audio" entry and unknown streams are not found', () {
    expect(webOsAudioTrackPosition(streams, AudioStreamModel.no(), 2), isNull);
    expect(webOsAudioTrackPosition(streams, _audio(9), 2), isNull);
  });
}
