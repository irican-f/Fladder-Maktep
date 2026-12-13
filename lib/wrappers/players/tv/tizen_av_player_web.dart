import 'dart:async';
import 'dart:developer';
import 'dart:js_interop';
import 'dart:typed_data';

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
import 'package:fladder/wrappers/players/tv/tizen/avplay_mapping.dart';
import 'package:fladder/wrappers/players/vtt_subtitles.dart';

@JS('webapis')
external _WebApis? get _webapis;

extension type _WebApis._(JSObject _) implements JSObject {
  external _AvPlay get avplay;
}

extension type _AvPlay._(JSObject _) implements JSObject {
  external void open(String url);
  external void close();
  external void prepareAsync(JSFunction onSuccess, JSFunction onError);
  external void play();
  external void pause();
  external void stop();
  external void seekTo(int milliseconds, JSFunction onSuccess, JSFunction onError);
  external String getState();
  external int getDuration();
  external void setListener(_AvPlayListener listener);
  external void setDisplayRect(int x, int y, int width, int height);
  external void setDisplayMethod(String method);
  external void setSelectTrack(String type, int index);
  external JSArray<_AvPlayTrackInfo> getTotalTrackInfo();
  external JSArray<_AvPlayTrackInfo> getCurrentStreamInfo();
  external void setSilentSubtitle(bool silent);
  external void suspend();
  external void restore();
}

extension type _AvPlayTrackInfo._(JSObject _) implements JSObject {
  external int get index;
  external String get type;
}

extension type _AvPlayListener._(JSObject _) implements JSObject {
  external factory _AvPlayListener({
    JSFunction onbufferingstart,
    JSFunction onbufferingcomplete,
    JSFunction oncurrentplaytime,
    JSFunction onstreamcompleted,
    JSFunction onerror,
    JSFunction onerrormsg,
  });
}

/// The route's video surface reports its rect through this key; other `videoWidget` callers (mini player, PiP,
/// blur) get nothing, since there is one video plane.
const _playerSurfaceKey = Key('VideoPlayer');

/// Samsung `webapis.avplay`, drawn on the TV's video plane behind the page.
class TizenAvPlayer extends BasePlayer {
  final StreamController<PlayerState> _stateController = StreamController.broadcast();
  late final Stream<Duration> _positionStream = _stateController.stream.map((state) => state.position);

  final VttSubtitleTrack _subtitles = VttSubtitleTrack('TizenAvPlayer');

  int _generation = 0;
  int? _pendingAudioIndex;
  BoxFit _fit = BoxFit.contain;
  Rect? _rect;
  Timer? _rectDebounce;
  bool _initialized = false;

  // AVPlay is one per page but the app can create several TizenAvPlayers: one visibility listener for all of them,
  // or each would suspend and restore AVPlay in turn and leave it paused.
  static bool _listeningToVisibility = false;
  static bool _suspended = false;
  bool _seeking = false;
  Duration? _queuedSeek;

  static _AvPlay? get _av => _webapis?.avplay;

  static String get _avState {
    try {
      return _av?.getState() ?? 'NONE';
    } catch (_) {
      return 'NONE';
    }
  }

  static bool get _started => const {'PLAYING', 'PAUSED'}.contains(_avState);

  void _emit() {
    if (!_stateController.isClosed) {
      _stateController.add(lastState);
    }
  }

  @override
  bool get drawsBehindPage => true;

  @override
  bool get supportsFractionalSpeed => false;

  @override
  Stream<PlayerState> get stateStream => _stateController.stream;

  @override
  Future<void> init(VideoPlayerSettingsModel settings, {bool lowResourceMode = false}) async {
    if (_initialized) {
      return;
    }
    _initialized = true;
    if (web.document.getElementById('fladder-avplay') == null) {
      final object = web.document.createElement('object')
        ..id = 'fladder-avplay'
        ..setAttribute('type', 'application/avplayer')
        ..setAttribute('style', 'position:fixed;left:0;top:0;width:100%;height:100%;pointer-events:none;z-index:-1');
      web.document.body?.prepend(object);
    }
    if (!_listeningToVisibility) {
      _listeningToVisibility = true;
      web.document.addEventListener('visibilitychange', _onVisibilityChange.toJS);
    }
  }

  static void _onVisibilityChange(web.Event _) {
    final av = _av;
    if (av == null) {
      return;
    }
    try {
      if (web.document.hidden) {
        if (_started) {
          av.suspend();
          _suspended = true;
        }
      } else if (_suspended) {
        _suspended = false;
        // With a URL and resume time the emulator stays in IDLE; without, it comes back as it was (playing or paused).
        av.restore();
      }
    } catch (error) {
      log('TizenAvPlayer: suspend/restore failed: $error');
    }
  }

  @override
  Future<void> loadVideo(
    String url,
    bool play, {
    Duration startPosition = Duration.zero,
    bool isLiveStream = false,
  }) async {
    final av = _av;
    final generation = ++_generation;
    _suspended = false;
    _pendingAudioIndex = null;
    _subtitles.clear();
    lastState.update(
      playing: false,
      completed: false,
      buffering: true,
      position: startPosition,
      duration: Duration.zero,
      error: false,
    );
    if (av == null) {
      _fail('webapis.avplay is not available');
      return;
    }
    try {
      av.close();
      av.open(url);
      av.setListener(_listener());
      av.setDisplayMethod(avPlayDisplayMethod(_fit));
      // Prepared on a hidden rect, the emulator never shows the picture, even once the rect changes: prepare on the
      // route's rect, or full screen until it has reported one, and hide afterwards if the route is still not shown.
      _applyRect(prepare: true);
      if (!isLiveStream && startPosition > Duration.zero) {
        await _seekTo(av, startPosition);
      }
      final prepared = Completer<void>();
      av.prepareAsync(
        (() => prepared.complete()).toJS,
        ((JSAny? error) => prepared.completeError(error.toString())).toJS,
      );
      await prepared.future;
      _applyRect();
    } catch (error) {
      if (generation == _generation) {
        _fail(error.toString());
      }
      return;
    }
    if (generation != _generation) {
      return;
    }
    try {
      av.setSilentSubtitle(true);
    } catch (_) {
      // Files without subtitle tracks may refuse it; AVPlay then has nothing of its own to draw anyway.
    }
    lastState.update(duration: Duration(milliseconds: av.getDuration()), buffering: false);
    if (play) {
      await this.play();
    } else {
      _emit();
    }
  }

  _AvPlayListener _listener() => _AvPlayListener(
    onbufferingstart: (() {
      lastState.update(buffering: true);
      _emit();
    }).toJS,
    onbufferingcomplete: (() {
      lastState.update(buffering: false);
      _emit();
    }).toJS,
    oncurrentplaytime: ((int milliseconds) {
      _applyPendingAudio();
      // Ticks from before an in-flight seek would undo its position, and the next relative seek would start there.
      if (_seeking) {
        return;
      }
      lastState.update(position: Duration(milliseconds: milliseconds));
      _emit();
    }).toJS,
    onstreamcompleted: (() {
      lastState.update(completed: true, playing: false);
      _emit();
    }).toJS,
    onerror: ((JSAny? type) {
      _fail('$type');
    }).toJS,
    onerrormsg: ((JSAny? type, JSAny? message) {
      _fail('$type: $message');
    }).toJS,
  );

  void _fail(String message) {
    log('TizenAvPlayer: $message');
    lastState.update(error: true, errorMessage: message, playing: false, buffering: false);
    _emit();
  }

  Future<void> _seekTo(_AvPlay av, Duration position) {
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) {
        done.complete();
      }
    }

    try {
      // AVPlay can call both back for one seek.
      av.seekTo(position.inMilliseconds, finish.toJS, ((JSAny? error) => finish()).toJS);
    } catch (error) {
      log('TizenAvPlayer: seekTo failed: $error');
      finish();
    }
    // A seek while playing rebuffers (seconds on the emulator); one in IDLE may never call back.
    final timeout = _avState == 'IDLE' ? const Duration(seconds: 2) : const Duration(seconds: 15);
    return done.future.timeout(timeout, onTimeout: () {});
  }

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
  Widget? videoWidget(Key key, BoxFit fit) =>
      key == _playerSurfaceKey ? _AvPlaySurface(key: key, fit: fit, onRect: _reportRect) : null;

  void _reportRect(Rect? rect, BoxFit fit) {
    _rectDebounce?.cancel();
    if (fit != _fit) {
      _fit = fit;
      try {
        _av?.setDisplayMethod(avPlayDisplayMethod(fit));
      } catch (_) {
        // Only valid once opened; loadVideo applies it then.
      }
    }
    if (rect == null) {
      // The route is gone (mini player): the plane must not show through whatever page is underneath.
      _rect = null;
      _applyRect();
      return;
    }
    if (rect == _rect) {
      return;
    }
    _rectDebounce = Timer(const Duration(milliseconds: 100), () {
      _rect = rect;
      _applyRect();
    });
  }

  void _applyRect({bool prepare = false}) {
    final av = _av;
    if (av == null || _avState == 'NONE') {
      return;
    }
    final rect = _rect;
    try {
      if (rect == null && prepare) {
        av.setDisplayRect(0, 0, avPlayScreenWidth, avPlayScreenHeight);
      } else if (rect == null) {
        // 0x0 is ignored (the picture stays where it was); one pixel hides it.
        av.setDisplayRect(0, 0, 1, 1);
      } else {
        final scaled = avPlayDisplayRect(rect, web.window.innerWidth.toDouble());
        av.setDisplayRect(scaled.x, scaled.y, scaled.width, scaled.height);
      }
    } catch (error) {
      log('TizenAvPlayer: setDisplayRect failed: $error');
    }
  }

  @override
  Future<void> play() async {
    final av = _av;
    if (av == null || !const {'READY', 'PAUSED', 'PLAYING'}.contains(_avState)) {
      return;
    }
    av.play();
    _applyPendingAudio();
    lastState.update(
      playing: true,
      completed: false,
      changeSource: PlaybackChangeSource.none,
      updateChangeSource: true,
    );
    _emit();
  }

  @override
  Future<void> pause() async {
    if (_avState == 'PLAYING') {
      _av?.pause();
    }
    lastState.update(playing: false, changeSource: PlaybackChangeSource.none, updateChangeSource: true);
    _emit();
  }

  @override
  Future<void> playOrPause() => lastState.playing ? pause() : play();

  @override
  Future<void> seek(Duration position) async {
    final av = _av;
    if (av == null || _avState == 'NONE') {
      return;
    }
    lastState.update(position: position, changeSource: PlaybackChangeSource.none, updateChangeSource: true);
    _emit();
    // AVPlay fails a seek issued while another one is still buffering: keep only the latest target for after it.
    _queuedSeek = position;
    if (_seeking) {
      return;
    }
    _seeking = true;
    try {
      for (var target = _queuedSeek; target != null; target = _queuedSeek) {
        _queuedSeek = null;
        await _seekTo(av, target);
      }
    } finally {
      _seeking = false;
    }
  }

  /// AVPlay has no volume of its own; the remote drives the TV's.
  @override
  Future<void> setVolume(double volume) async {}

  /// AVPlay's other speeds are muted trick-play, not real speed.
  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> loop(bool loop) async {}

  @override
  Future<void> stop() async {
    _generation++;
    _suspended = false;
    _pendingAudioIndex = null;
    _subtitles.clear();
    try {
      _av?.stop();
    } catch (_) {
      // Already stopped or never opened.
    }
    try {
      _av?.close();
    } catch (_) {
      // Already closed.
    }
    lastState.update(playing: false, buffering: false, error: false);
    _emit();
  }

  @override
  Future<void> dispose() async {
    _rectDebounce?.cancel();
    await stop();
  }

  @override
  Future<Uint8List?> takeScreenshot() async => null;

  List<int> get _audioIndexes {
    try {
      return avPlayAudioIndexes(_av!.getTotalTrackInfo().toDart.map((t) => (index: t.index, type: t.type)));
    } catch (_) {
      return const [];
    }
  }

  void _applyPendingAudio() {
    final index = _pendingAudioIndex;
    if (index == null || !_started) {
      return;
    }
    _pendingAudioIndex = null;
    try {
      _av?.setSelectTrack('AUDIO', index);
    } catch (error) {
      log('TizenAvPlayer: setSelectTrack AUDIO $index failed: $error');
    }
  }

  @override
  Future<int> setAudioTrack(AudioStreamModel? model, PlaybackModel playbackModel) async {
    final wanted = model ?? playbackModel.defaultAudioStream;
    if (wanted == null) {
      return -1;
    }
    // The server picks the audio of a transcode (and of external audio); the reload applies it.
    if (playbackModel is TranscodePlaybackModel || !playbackModel.playerHandlesTrackSelection || wanted.isExternal) {
      return wanted.index;
    }
    final avIndex = avPlayAudioIndexFor(wanted, playbackModel.mediaStreams?.audioStreams ?? [], _audioIndexes);
    if (avIndex == null) {
      log('TizenAvPlayer: no AVPlay audio track for stream ${wanted.index}');
      return wanted.index;
    }
    _pendingAudioIndex = avIndex;
    _applyPendingAudio();
    return wanted.index;
  }

  @override
  bool get supportsTrackVerification => true;

  @override
  Future<int?> appliedAudioStreamIndex(PlaybackModel playbackModel) async {
    if (!_started) {
      return null;
    }
    try {
      final current = _av!.getCurrentStreamInfo().toDart.where((t) => t.type == 'AUDIO').firstOrNull;
      if (current == null) {
        return null;
      }
      return streamIndexForAvPlayAudio(current.index, playbackModel.mediaStreams?.audioStreams ?? [], _audioIndexes);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int> setSubtitleTrack(SubStreamModel? model, PlaybackModel playbackModel) async {
    final wanted = model ?? playbackModel.defaultSubStream;
    if (wanted == null || wanted.index == SubStreamModel.no().index) {
      _subtitles.clear();
      return -1;
    }
    final url = wanted.vttUrl;
    // No delivery URL: the server burns it in, and the optimistic index makes shouldReload transcode.
    if (url == null) {
      _subtitles.clear();
      return wanted.index;
    }
    await _subtitles.load(url);
    return wanted.index;
  }

  @override
  Widget? subtitles(bool showOverlay, {GlobalKey? controlsKey}) =>
      _subtitles.widget(positionStream: _positionStream, showOverlay: showOverlay, controlsKey: controlsKey);

  @override
  Future<void> shiftSubtitleOffset(Duration offset) async => _subtitles.shift(offset);

  @override
  void applySubtitleSettings(SubtitleSettingsModel settings) => _subtitles.applySettings(settings);
}

/// Transparent box over which the video plane shows; reports its global rect after each layout, and null once gone.
class _AvPlaySurface extends StatefulWidget {
  const _AvPlaySurface({required this.fit, required this.onRect, super.key});

  final BoxFit fit;
  final void Function(Rect? rect, BoxFit fit) onRect;

  @override
  State<_AvPlaySurface> createState() => _AvPlaySurfaceState();
}

class _AvPlaySurfaceState extends State<_AvPlaySurface> {
  @override
  void dispose() {
    widget.onRect(null, widget.fit);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = mounted ? context.findRenderObject() as RenderBox? : null;
      if (box == null || !box.hasSize) {
        return;
      }
      widget.onRect(box.localToGlobal(Offset.zero) & box.size, widget.fit);
    });
    return const SizedBox.expand();
  }
}
