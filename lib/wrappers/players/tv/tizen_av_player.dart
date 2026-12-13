import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/wrappers/players/base_player.dart';
import 'package:fladder/wrappers/players/player_states.dart';

/// Native stub of the web-only TizenAvPlayer (Samsung `webapis.avplay`, drawn on the TV's video plane behind the page): never selected outside a TV web build.
class TizenAvPlayer extends BasePlayer {
  @override
  bool get drawsBehindPage => true;

  @override
  bool get supportsFractionalSpeed => false;

  @override
  Stream<PlayerState> get stateStream => const Stream<PlayerState>.empty();

  @override
  Future<void> init(VideoPlayerSettingsModel settings, {bool lowResourceMode = false}) async {}

  @override
  Widget? videoWidget(Key key, BoxFit fit) => null;

  @override
  Widget? subtitles(bool showOverlay, {GlobalKey? controlsKey}) => null;

  @override
  Future<void> dispose() async {}

  @override
  Future<void> open(BuildContext context) async {}

  @override
  Future<void> loadVideo(
    String url,
    bool play, {
    Duration startPosition = Duration.zero,
    bool isLiveStream = false,
  }) async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> playOrPause() async {}

  @override
  Future<void> loop(bool loop) async {}

  @override
  Future<Uint8List?> takeScreenshot() async => null;

  @override
  Future<int> setSubtitleTrack(SubStreamModel? model, PlaybackModel playbackModel) async => -1;

  @override
  Future<int> setAudioTrack(AudioStreamModel? model, PlaybackModel playbackModel) async => -1;
}
