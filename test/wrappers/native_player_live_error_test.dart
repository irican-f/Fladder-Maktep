import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/src/video_player_helper.g.dart';
import 'package:fladder/wrappers/players/native_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final method in ['open', 'stop']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
      'dev.flutter.pigeon.nl_jknaapen_fladder.video.VideoPlayerApi.$method',
      (_) async => VideoPlayerApi.pigeonChannelCodec.encodeMessage([true]),
    );
  }

  PlaybackState frame({bool failed = false, bool playing = false}) => PlaybackState(
    position: 0,
    buffered: 0,
    duration: 0,
    playing: playing,
    buffering: false,
    completed: false,
    failed: failed,
  );

  test('live: a link that dies is an error; the one before is not the next one\'s', () async {
    final player = NativePlayer();
    await player.loadVideo('http://site/a', true, isLiveStream: true);
    await player.onPlaybackStateChanged(frame(playing: true));
    expect(player.lastState.error, isFalse);
    await player.onPlaybackStateChanged(frame(failed: true));
    expect(player.lastState.error, isTrue);

    await player.loadVideo('http://site/b', true, isLiveStream: true);
    // Still the error of the first link.
    await player.onPlaybackStateChanged(frame(failed: true));
    expect(player.lastState.error, isFalse);
    await player.onPlaybackStateChanged(frame(playing: true));
    await player.onPlaybackStateChanged(frame(failed: true));
    expect(player.lastState.error, isTrue);
  });

  test('a film is left as it was, and so is a player that was stopped', () async {
    final player = NativePlayer();
    await player.loadVideo('http://site/film', true);
    await player.onPlaybackStateChanged(frame(playing: true));
    await player.onPlaybackStateChanged(frame(failed: true));
    expect(player.lastState.error, isFalse);

    await player.loadVideo('http://site/a', true, isLiveStream: true);
    await player.onPlaybackStateChanged(frame(playing: true));
    await player.stop();
    await player.onPlaybackStateChanged(frame(failed: true));
    expect(player.lastState.error, isFalse);
  });
}
