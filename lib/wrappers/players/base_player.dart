import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/models/settings/subtitle_settings_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/wrappers/players/player_states.dart';

const libassFallbackFont = "assets/mp-font.ttf";
const libassFallbackFontName = "Droid Sans Fallback";

/// Lets the full-screen player route be found and removed from the navigator (SyncPlay leave/kick/stop).
const String videoPlayerRouteName = 'fladder/video_player';

abstract class BasePlayer {
  Stream<PlayerState> get stateStream;
  PlayerState lastState = PlayerState();

  /// Whether the backend is really playing: on mpv [lastState.playing] only means "not paused by the user",
  /// so anything that must know whether a `play()` took reads this instead. media-kit overrides it.
  bool get isPlaying => lastState.playing;

  /// Route pushed by [open] for Flutter-rendered players; null for the native activity and once popped.
  Route<void>? playerRoute;

  Future<void> init(VideoPlayerSettingsModel settings, {bool lowResourceMode = false});
  Widget? videoWidget(Key key, BoxFit fit);
  Widget? subtitles(bool showOverlay, {GlobalKey? controlsKey});
  Future<void> dispose();
  Future<void> open(BuildContext context);
  Future<void> loadVideo(String url, bool play, {Duration startPosition = Duration.zero, bool isLiveStream = false});

  /// Whether [nextHeaders] reach the server: a browser never lets a page choose its Referer.
  bool get canSendHeaders => false;

  /// In a browser: JellyBot relays the live streams that need a header.
  bool get wantsRelay => false;

  /// Sent with every request of the next [loadVideo], and only that one.
  Map<String, String> nextHeaders = const {};

  @protected
  Map<String, String> takeHeaders() {
    final headers = nextHeaders;
    nextHeaders = const {};
    return headers;
  }

  Future<void> seek(Duration position);
  Future<void> play();
  Future<void> setVolume(double volume);
  Future<void> setSpeed(double speed);
  Future<void> pause();
  Future<void> stop();
  Future<void> playOrPause();
  Future<void> loop(bool loop);
  Future<void> skipToNext() async {}
  Future<void> skipToPrevious() async {}
  Future<void> addToPlaylist(String url) async {}
  Future<void> removeFromPlaylist(int index) async {}
  Future<void> playerNext() async {}
  Future<void> playerPrevious() async {}
  Stream<int> get playlistIndexStream => const Stream<int>.empty();
  Future<Uint8List?> takeScreenshot();
  Future<int> setSubtitleTrack(SubStreamModel? model, PlaybackModel playbackModel);
  Future<int> setAudioTrack(AudioStreamModel? model, PlaybackModel playbackModel);

  /// Whether this backend can report the tracks it is actually using
  /// ([appliedAudioStreamIndex]/[appliedSubStreamIndex]) — lets callers skip
  /// post-load verification entirely on backends that never can.
  bool get supportsTrackVerification => false;

  /// Jellyfin stream index of the audio track the player is *actually*
  /// using, or null when the backend can't tell (then nothing is verified).
  Future<int?> appliedAudioStreamIndex(PlaybackModel playbackModel) async => null;

  /// Jellyfin stream index of the subtitle track the player is *actually*
  /// using, or null when the backend can't tell (then nothing is verified).
  Future<int?> appliedSubStreamIndex(PlaybackModel playbackModel) async => null;

  /// The picture sits on a plane behind the Flutter page (Samsung AVPlay), so the player screen must not paint
  /// over it.
  bool get drawsBehindPage => false;

  /// Whether [setSpeed] accepts values other than 1.0. When false, the speed control is hidden and SyncPlay
  /// corrects drift by seeking.
  bool get supportsFractionalSpeed => true;

  Future<void> resetTracksToAuto() async {}
  Future<void> shiftSubtitleOffset(Duration offset) async {}
  void applySubtitleSettings(SubtitleSettingsModel settings) {}

  Uri? isValidUrl(String input) {
    try {
      final uri = Uri.tryParse(input);
      if (uri != null && uri.isAbsolute && (uri.scheme == 'http' || uri.scheme == 'https')) {
        return uri;
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }
}
