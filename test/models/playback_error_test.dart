import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/playback/playback_error.dart';

void main() {
  const at = Duration(seconds: 42);

  group('isPlaybackStuck', () {
    test('error then progress within the grace period: no card', () {
      expect(
        isPlaybackStuck(
          positionAtError: at,
          position: at + const Duration(milliseconds: 500),
          elapsed: playbackErrorGrace,
        ),
        isFalse,
      );
    });

    test('error and no progress for the grace period: card', () {
      expect(isPlaybackStuck(positionAtError: at, position: at, elapsed: playbackErrorGrace), isTrue);
    });

    test('no progress yet, but the grace period has not passed: no card yet', () {
      expect(isPlaybackStuck(positionAtError: at, position: at, elapsed: const Duration(seconds: 1)), isFalse);
    });

    test('a buffering player gets the longer grace', () {
      expect(
        isPlaybackStuck(
          positionAtError: at,
          position: at,
          elapsed: playbackErrorGrace,
          grace: playbackErrorBufferingGrace,
        ),
        isFalse,
      );
    });
  });

  group('hasPlaybackRecovered', () {
    const tick = Duration(milliseconds: 500);

    test('forward progress while playing after the card showed clears it', () {
      expect(
        hasPlaybackRecovered(previousPosition: at + tick, position: at + tick * 2, playing: true, buffering: false),
        isTrue,
      );
    });

    test('a seek during a failure keeps the card', () {
      // The seek reports one new position and the dead stream reports nothing after it.
      expect(
        hasPlaybackRecovered(
          previousPosition: null,
          position: at + const Duration(minutes: 5),
          playing: true,
          buffering: false,
        ),
        isFalse,
      );
    });

    test('no recovery while buffering, paused or moving backwards', () {
      expect(hasPlaybackRecovered(previousPosition: at, position: at + tick, playing: true, buffering: true), isFalse);
      expect(
        hasPlaybackRecovered(previousPosition: at, position: at + tick, playing: false, buffering: false),
        isFalse,
      );
      expect(hasPlaybackRecovered(previousPosition: at, position: at - tick, playing: true, buffering: false), isFalse);
    });
  });

  group('playbackErrorReasonOf', () {
    test('classifies known messages', () {
      expect(playbackErrorReasonOf('MEDIA_ERR_SRC_NOT_SUPPORTED'), PlaybackErrorReason.format);
      expect(playbackErrorReasonOf('Failed to initialize a decoder for codec hevc'), PlaybackErrorReason.format);
      expect(playbackErrorReasonOf('ClientException: Connection reset by peer'), PlaybackErrorReason.network);
      expect(playbackErrorReasonOf('MEDIA_ERR_NETWORK'), PlaybackErrorReason.network);
      expect(playbackErrorReasonOf('http: HTTP error 500 Internal Server Error'), PlaybackErrorReason.server);
      expect(playbackErrorReasonOf('Failed to open https://host/videos/x/master.m3u8'), PlaybackErrorReason.server);
    });

    test('anything else is unknown', () {
      expect(playbackErrorReasonOf(null), PlaybackErrorReason.unknown);
      expect(playbackErrorReasonOf(''), PlaybackErrorReason.unknown);
      expect(playbackErrorReasonOf('something odd'), PlaybackErrorReason.unknown);
    });
  });
}
