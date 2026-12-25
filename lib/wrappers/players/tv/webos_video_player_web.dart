import 'dart:async';
import 'dart:developer';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';

import 'package:web/web.dart' as web;

import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/models/playback/transcode_playback_model.dart';
import 'package:fladder/models/settings/subtitle_settings_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/screens/video_player/video_player.dart' as video_screen;
import 'package:fladder/src/video_player_helper.g.dart' show PlaybackChangeSource;
import 'package:fladder/wrappers/players/base_player.dart';
import 'package:fladder/wrappers/players/player_states.dart';
import 'package:fladder/wrappers/players/vtt_subtitles.dart';
import 'package:fladder/wrappers/players/tv/webos/webos_audio_tracks.dart';
import 'package:fladder/wrappers/players/tv/webos/webos_source.dart';

const _viewType = 'fladder-webos-video';

/// LG webOS's own `<video>` element: the TV's hardware pipeline, with `mediaOption` for the start position and
/// local audio-track switching where webOS exposes `audioTracks`. Subtitles are the server's WebVTT, drawn by
/// Flutter ([VttSubtitleTrack]); the element's own text tracks are never used.
class WebOsVideoPlayer extends BasePlayer {
  // One element for the app's lifetime: the view factory can only be registered once.
  static web.HTMLVideoElement? _sharedVideo;

  /// The instance that loaded the current source: a replaced player disposed late must not stop its successor.
  static WebOsVideoPlayer? _owner;

  final _stateController = StreamController<PlayerState>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _subscriptions = <StreamSubscription<web.Event>>[];
  final VttSubtitleTrack _subtitles = VttSubtitleTrack('WebOsVideoPlayer');
  Duration _startPosition = Duration.zero;

  /// Whether playback was asked for: Chromium pauses a media element whenever Flutter moves the platform view
  /// out of the document (route and overlay changes), and such a pause must not stop playback.
  bool _wantPlaying = false;
  Timer? _resumeTimer;

  web.HTMLVideoElement get _video => _sharedVideo!;

  @override
  bool get supportsFractionalSpeed => false;

  @override
  Stream<PlayerState> get stateStream => _stateController.stream;

  void _emit() {
    if (!_stateController.isClosed) {
      _stateController.add(lastState);
    }
  }

  @override
  Future<void> init(VideoPlayerSettingsModel settings, {bool lowResourceMode = false}) async {
    if (_sharedVideo == null) {
      final video = web.HTMLVideoElement()
        ..autoplay = false
        ..controls = false
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.backgroundColor = 'black';
      _sharedVideo = video;
      ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => video);
    }
    await _cancelSubscriptions();
    _subscriptions.addAll(_listenToVideo(_video));
  }

  /// Copies before awaiting: init and dispose can overlap when the wrapper swaps players.
  Future<void> _cancelSubscriptions() async {
    final subscriptions = [..._subscriptions];
    _subscriptions.clear();
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }

  List<StreamSubscription<web.Event>> _listenToVideo(web.HTMLVideoElement video) {
    StreamSubscription<web.Event> on(web.EventStreamProvider<web.Event> provider, void Function() handler) =>
        provider.forTarget(video).listen((_) => handler());

    return [
      on(web.EventStreamProviders.timeUpdateEvent, () {
        final position = _seconds(video.currentTime);
        lastState.update(position: position);
        if (!_positionController.isClosed) {
          _positionController.add(position);
        }
        _emit();
      }),
      on(web.EventStreamProviders.durationChangeEvent, () {
        lastState.update(duration: _seconds(video.duration));
        _emit();
      }),
      on(web.EventStreamProviders.waitingEvent, () {
        lastState.update(buffering: true);
        _emit();
      }),
      on(web.EventStreamProviders.playingEvent, () {
        lastState.update(buffering: false, playing: true);
        _emit();
      }),
      on(web.EventStreamProviders.playEvent, () {
        lastState.update(playing: true);
        _emit();
      }),
      on(web.EventStreamProviders.pauseEvent, () {
        if (_wantPlaying && !video.ended) {
          _resumeWhenAttached(video);
          return;
        }
        lastState.update(playing: false);
        _emit();
      }),
      on(web.EventStreamProviders.canPlayEvent, () {
        // A load that doesn't play (SyncPlay waits for the group) is ready here, not on `playing`.
        lastState.update(buffering: false);
        _emit();
      }),
      on(web.EventStreamProviders.endedEvent, () {
        _wantPlaying = false;
        lastState.update(completed: true, playing: false);
        _emit();
      }),
      on(web.EventStreamProviders.progressEvent, () {
        final buffered = video.buffered;
        if (buffered.length > 0) {
          lastState.update(buffer: _seconds(buffered.end(buffered.length - 1)));
          _emit();
        }
      }),
      on(web.EventStreamProviders.loadedMetadataEvent, () {
        lastState.update(duration: _seconds(video.duration));
        // The Simulator (and maybe older firmware) ignores mediaOption: seek once it's clear nothing moved.
        if (_startPosition > Duration.zero && video.currentTime < 1) {
          video.currentTime = _startPosition.inMilliseconds / 1000;
        }
        _emit();
      }),
      on(web.EventStreamProviders.errorEvent, () {
        final error = video.error;
        // A src cleared by stop() reports MEDIA_ERR_SRC_NOT_SUPPORTED on an empty element: not a real failure.
        if (error == null || video.querySelector('source') == null) {
          return;
        }
        lastState.update(error: true, errorMessage: '${_mediaErrorName(error.code)}: ${error.message}');
        _emit();
      }),
    ];
  }

  /// Plays again once the element is back in the document; gives up after ~2 s or when playback is no longer wanted.
  void _resumeWhenAttached(web.HTMLVideoElement video) {
    _resumeTimer?.cancel();
    var ticks = 0;
    _resumeTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!_wantPlaying || ++ticks > 40) {
        timer.cancel();
        return;
      }
      if (video.isConnected) {
        timer.cancel();
        video.play().toDart.ignore();
      }
    });
  }

  static Duration _seconds(num seconds) =>
      seconds.isFinite ? Duration(milliseconds: (seconds * 1000).round()) : Duration.zero;

  static String _mediaErrorName(int code) => switch (code) {
    1 => 'MEDIA_ERR_ABORTED',
    2 => 'MEDIA_ERR_NETWORK',
    3 => 'MEDIA_ERR_DECODE',
    4 => 'MEDIA_ERR_SRC_NOT_SUPPORTED',
    _ => 'MEDIA_ERR_UNKNOWN',
  };

  @override
  Widget? videoWidget(Key key, BoxFit fit) {
    if (_sharedVideo == null) {
      return null;
    }
    _video.style.objectFit = switch (fit) {
      BoxFit.cover => 'cover',
      BoxFit.fill => 'fill',
      BoxFit.none => 'none',
      BoxFit.scaleDown => 'scale-down',
      _ => 'contain',
    };
    return HtmlElementView(key: key, viewType: _viewType);
  }

  @override
  Widget? subtitles(bool showOverlay, {GlobalKey? controlsKey}) =>
      _subtitles.widget(positionStream: _positionController.stream, showOverlay: showOverlay, controlsKey: controlsKey);

  @override
  void applySubtitleSettings(SubtitleSettingsModel settings) => _subtitles.applySettings(settings);

  @override
  Future<void> shiftSubtitleOffset(Duration offset) async => _subtitles.shift(offset);

  @override
  Future<void> open(BuildContext context) async {
    final route = MaterialPageRoute<void>(
      settings: const RouteSettings(name: videoPlayerRouteName),
      builder: (context) => const video_screen.VideoPlayer(),
    );
    playerRoute = route;
    await Navigator.of(context, rootNavigator: true).push(route);
    if (identical(playerRoute, route)) {
      playerRoute = null;
    }
  }

  @override
  Future<void> loadVideo(
    String url,
    bool play, {
    Duration startPosition = Duration.zero,
    bool isLiveStream = false,
  }) async {
    final video = _video;
    _owner = this;
    _releaseSource(video);
    _startPosition = isLiveStream ? Duration.zero : startPosition;
    _subtitles.clear(resetOffset: true);
    lastState = PlayerState(position: _startPosition, buffering: true);
    _emit();
    final source = web.HTMLSourceElement()
      ..src = url
      ..type = webOsSourceType(url, _startPosition, isLive: isLiveStream);
    video
      ..append(source)
      ..load();
    if (play) {
      await this.play();
    }
  }

  /// Pauses and empties the element so webOS releases its hardware decoder.
  void _releaseSource(web.HTMLVideoElement video) {
    _wantPlaying = false;
    _resumeTimer?.cancel();
    video
      ..pause()
      ..removeAttribute('src');
    while (true) {
      final source = video.querySelector('source');
      if (source == null) {
        break;
      }
      source.remove();
    }
    video.load();
  }

  void _userAction({bool? playing, Duration? position}) {
    lastState = lastState.update(
      playing: playing,
      position: position,
      changeSource: PlaybackChangeSource.none,
      updateChangeSource: true,
    );
    _emit();
  }

  @override
  Future<void> seek(Duration position) async {
    _video.currentTime = position.inMilliseconds / 1000;
    _userAction(position: position);
  }

  @override
  Future<void> play() async {
    _wantPlaying = true;
    try {
      await _video.play().toDart;
    } catch (error) {
      // Autoplay policy or a source error; the error event reports real failures.
      log('WebOsVideoPlayer: play() rejected: $error');
      // Only a refusal ends playback; an AbortError comes from a reload or a platform-view move, which resumes.
      if ('$error'.contains('NotAllowedError')) {
        _wantPlaying = false;
      }
    }
    _userAction(playing: _wantPlaying);
  }

  @override
  Future<void> pause() async {
    _wantPlaying = false;
    _resumeTimer?.cancel();
    _video.pause();
    _userAction(playing: false);
  }

  @override
  Future<void> playOrPause() => _video.paused ? play() : pause();

  @override
  Future<void> setVolume(double volume) async {
    _video.volume = (volume / 100).clamp(0.0, 1.0);
    lastState.update(volume: volume);
    _emit();
  }

  @override
  Future<void> setSpeed(double speed) async {
    // webOS plays HLS at 1.0 only; supportsFractionalSpeed hides every other speed.
    if (speed != 1.0) {
      return;
    }
    _video.playbackRate = 1.0;
    lastState.update(rate: 1.0);
    _emit();
  }

  @override
  Future<void> loop(bool loop) async => _video.loop = loop;

  @override
  Future<void> stop() async {
    if (_sharedVideo != null && (_owner == null || identical(_owner, this))) {
      _releaseSource(_video);
    }
    lastState.update(playing: false);
    _emit();
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _cancelSubscriptions();
    await _stateController.close();
    await _positionController.close();
  }

  @override
  Future<Uint8List?> takeScreenshot() async => null;

  /// webOS's `audioTracks`, when the element exposes it (desktop Chromium, and so the Simulator, doesn't).
  web.AudioTrackList? get _audioTracks {
    final video = _sharedVideo;
    if (video == null) {
      return null;
    }
    final tracks = video.getProperty<JSAny?>('audioTracks'.toJS);
    return tracks.isDefinedAndNotNull ? tracks as web.AudioTrackList : null;
  }

  List<AudioStreamModel> _fileAudioStreams(PlaybackModel playbackModel) =>
      playbackModel.mediaStreams?.audioStreams ?? const [];

  @override
  bool get supportsTrackVerification => _audioTracks != null;

  @override
  Future<int> setAudioTrack(AudioStreamModel? model, PlaybackModel playbackModel) async {
    final wanted = model ?? playbackModel.defaultAudioStream;
    if (wanted == null) {
      return -1;
    }
    if (wanted.index == AudioStreamModel.no().index) {
      _video.muted = true;
      return wanted.index;
    }
    _video.muted = false;
    final tracks = _audioTracks;
    if (playbackModel is! TranscodePlaybackModel && playbackModel.playerHandlesTrackSelection && tracks != null) {
      final position = webOsAudioTrackPosition(_fileAudioStreams(playbackModel), wanted, tracks.length);
      if (position != null) {
        for (var i = 0; i < tracks.length; i++) {
          tracks[i].enabled = i == position;
        }
      }
    }
    // Not switched locally (transcode, external stream or no usable audioTracks): the requested index makes
    // shouldReload ask the server for a stream carrying it, as LibMPV does on web.
    return wanted.index;
  }

  @override
  Future<int?> appliedAudioStreamIndex(PlaybackModel playbackModel) async {
    final tracks = _audioTracks;
    if (tracks == null) {
      return null;
    }
    final streams = _fileAudioStreams(playbackModel).where((stream) => !stream.isExternal).toList();
    if (streams.length != tracks.length) {
      return null;
    }
    for (var i = 0; i < tracks.length; i++) {
      if (tracks[i].enabled) {
        return streams[i].index;
      }
    }
    return null;
  }

  @override
  Future<int> setSubtitleTrack(SubStreamModel? model, PlaybackModel playbackModel) async {
    final wanted = model ?? playbackModel.defaultSubStream;
    if (wanted == null || wanted.index == SubStreamModel.no().index) {
      _subtitles.clear();
      return -1;
    }
    final url = wanted.vttUrl;
    if (url == null || url.isEmpty) {
      // Image subtitles (Encode) have no delivery URL: the index triggers the burned-in transcode reload.
      _subtitles.clear();
      return wanted.index;
    }
    await _subtitles.load(url);
    return wanted.index;
  }
}
