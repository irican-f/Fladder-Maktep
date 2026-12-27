import 'dart:async';
import 'dart:developer';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:async/async.dart';
import 'package:audio_session/audio_session.dart';
import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart' as mpv;
import 'package:media_kit_video/media_kit_video.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/audio_model.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/playback/playback_error.dart';
import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/models/playback/transcode_playback_model.dart';
import 'package:fladder/models/settings/subtitle_settings_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/providers/settings/subtitle_settings_provider.dart';
import 'package:fladder/screens/video_player/video_player.dart' as video_screen;
import 'package:fladder/util/mpv_track_mapping.dart';
import 'package:fladder/util/subtitle_position_calculator.dart';
import 'package:fladder/wrappers/players/base_player.dart';
import 'package:fladder/wrappers/players/player_states.dart';
import 'package:fladder/wrappers/players/rtx_super_resolution.dart';
import 'package:fladder/wrappers/players/vtt_subtitles.dart';

class LibMPV extends BasePlayer {
  mpv.Player? _player;
  VideoController? _controller;
  Duration _subtitleOffset = Duration.zero;

  /// Web only: media_kit there can't select a track inside the HLS stream, so text subtitles come from the server as
  /// WebVTT and are drawn in Flutter, as on the TVs.
  final VttSubtitleTrack _webSubtitles = VttSubtitleTrack('LibMPV');
  final ValueNotifier<bool> _internalSubtitleRenderer = ValueNotifier(false);

  final StreamController<PlayerState> _stateController = StreamController.broadcast();
  @override
  Stream<PlayerState> get stateStream => _stateController.stream;

  bool _replayGainFallbackLogged = false;
  VideoPlayerSettingsModel _settings = VideoPlayerSettingsModel();
  bool _lowResourceMode = false;

  RestartableTimer? _retryTimer;
  DateTime _firstLoadAttempt = DateTime.now();
  final Duration _maxRetryDuration = const Duration(minutes: 1);
  final Duration _currentRetryDuration = const Duration(seconds: 5);
  Completer<void>? _loadCompleter;
  final List<StreamSubscription> _playerStreamSubs = [];
  Timer? _errorCheckTimer;
  Duration? _positionAtError;
  Duration? _positionSinceError;
  double _preferredVolume = 100;
  int _crossfadeGeneration = 0;
  Timer? _fadeTimer;
  Duration get playPauseFadeDuration => const Duration(milliseconds: 175);
  AudioSession? _audioSession;

  bool _musicPaused = false;
  bool _loopFile = false;
  bool _finishCrossfade = false;
  int pauseCount = 0;
  final StreamController<int> _playlistIndexController = StreamController.broadcast();
  bool _musicPlaybackMode = false;

  void setMusicPlaybackMode(bool enabled) {
    _musicPlaybackMode = enabled;
    if (!enabled) _musicPaused = false;
    setState(lastState);
  }

  Future<void> setupAudioSession() async {
    _audioSession = await AudioSession.instance;
    await _audioSession?.configure(const AudioSessionConfiguration.music());
  }

  Future<void> updateSettings(VideoPlayerSettingsModel settings) async {
    _settings = settings;
  }

  @override
  Future<void> init(VideoPlayerSettingsModel settings, {bool lowResourceMode = false}) async {
    _settings = settings;
    _lowResourceMode = lowResourceMode;
    dispose();

    mpv.MediaKit.ensureInitialized();

    final player = await _createPlayer();
    _player = player;
    _controller = VideoController(
      player,
      configuration: VideoControllerConfiguration(enableHardwareAcceleration: settings.hardwareAccel),
    );
    _setupPlayerStreams(player);

    if (player.platform is mpv.NativePlayer) {
      final nativePlayer = player.platform as dynamic;
      await nativePlayer.observeProperty('sid', (String _) async {
        final String codec = await nativePlayer.getProperty('current-tracks/sub/codec');
        _internalSubtitleRenderer.value = _needsInternalRenderer(codec);
        // Maktep: a picture has no text that the app could draw, so mpv shows it whatever the setting is.
        final shownByMpv = settings.useLibass ? _internalSubtitleRenderer.value : isImageSubtitleCodec(codec);
        await nativePlayer.setProperty('sub-visibility', shownByMpv ? 'yes' : 'no');
      });

      setupAudioSession();
    }

    await _applyReplayGainSettings();
  }

  Future<mpv.Player> _createPlayer() async {
    final player = mpv.Player(
      configuration: mpv.PlayerConfiguration(
        title: "nl.jknaapen.fladder",
        libassAndroidFont: libassFallbackFont,
        libassAndroidFontName: libassFallbackFontName,
        libass: !kIsWeb && _settings.useLibass,
        bufferSize: _settings.bufferSize * 1024 * 1024,
      ),
    );
    if (player.platform is mpv.NativePlayer) {
      final native = player.platform as dynamic;
      await native.setProperty('force-seekable', 'yes');
      await native.setProperty('gapless-audio', 'yes');
      await native.setProperty('cache', 'yes');
      await native.setProperty('demuxer-max-bytes', _lowResourceMode ? '64M' : '150M');
      await native.setProperty('network-timeout', '60');
      await native.setProperty('stream-buffer-size', '4M');
      await native.setProperty('prefetch-playlist', 'yes');
      if (defaultTargetPlatform == TargetPlatform.android) {
        await native.setProperty('ao', 'audiotrack');
      }
    }
    await player.setPlaylistMode(_loopFile ? mpv.PlaylistMode.single : mpv.PlaylistMode.none);
    return player;
  }

  void finishCrossfade() => _finishCrossfade = true;

  Future<void> setLoopFile(bool enabled) async {
    if (_loopFile == enabled) return;
    _loopFile = enabled;
    await _player?.setPlaylistMode(enabled ? mpv.PlaylistMode.single : mpv.PlaylistMode.none);
  }

  @override
  Future<void> dispose() async {
    _endMoveWatch();
    unawaited(_audioSession?.setActive(false));
    _fadeTimer?.cancel();
    _fadeTimer = null;
    _crossfadeGeneration++;
    _cancelPlayerStreams();
    _player?.stop();
    _player?.dispose();
    _player = null;
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void setState(PlayerState state) {
    final newState = state.update(playing: _musicPlaybackMode ? !_musicPaused : state.playing);
    lastState = newState;
    _stateController.add(newState);
  }

  void _cancelPlayerStreams() {
    _errorCheckTimer?.cancel();
    for (final sub in _playerStreamSubs) {
      sub.cancel();
    }
    _playerStreamSubs.clear();
  }

  void _setupPlayerStreams(mpv.Player player) {
    _playerStreamSubs.addAll([
      player.stream.playing.listen((value) {
        setState(lastState.update(playing: value));
      }),
      player.stream.buffering.listen((value) => setState(lastState.update(buffering: value))),
      player.stream.position.listen((value) {
        // Forward progress after a fatal error means the player recovered (its own reload retry, a late start).
        final positionAtError = _positionAtError;
        final recovered =
            lastState.error &&
            positionAtError != null &&
            hasPlaybackRecovered(
              previousPosition: _positionSinceError,
              position: value,
              playing: lastState.playing,
              buffering: lastState.buffering,
            );
        if (lastState.error && value != positionAtError) {
          _positionSinceError = value;
        }
        setState(lastState.update(position: value, error: recovered ? false : null));
      }),
      player.stream.duration.listen((value) => setState(lastState.update(duration: value))),
      player.stream.volume.listen((value) {
        setState(lastState.update(volume: value));
      }),
      player.stream.rate.listen((value) => setState(lastState.update(rate: value))),
      player.stream.buffer.listen((value) => setState(lastState.update(buffer: value))),
      player.stream.completed.listen((value) => setState(lastState.update(completed: value))),
      player.stream.playlist.listen((value) => _playlistIndexController.add(value.index)),
      player.stream.error.listen((message) => _onPlayerError(player, message)),
      if (_settings.rtxSuperResolution && rtxSuperResolutionSupported)
        player.stream.videoParams.listen((params) => applyRtxSuperResolution(player, _controller, params)),
    ]);
  }

  bool _failedWhilePlaying = false;

  /// media-kit forwards every mpv/browser error, many of them recoverable (a bad frame, an interrupted
  /// `play()`). Only one that leaves playback stuck - meant to play, yet no progress shortly after - is fatal.
  /// A buffering player gets longer (a transcode can take seconds to start), but a dead stream also just
  /// buffers, so buffering alone can't rule an error out. The flag clears itself once the position moves.
  void _onPlayerError(mpv.Player player, String message) {
    log('Player error: $message');
    final positionAtError = player.state.position;
    final grace = player.state.buffering ? playbackErrorBufferingGrace : playbackErrorGrace;
    // Maktep: a browser also pauses the video it gives up on. Only a pause asked here means that nothing is wrong.
    // Trying to play it again gives a second error, of a video that is paused by then.
    final isSecond = _errorCheckTimer?.isActive ?? false;
    _failedWhilePlaying = kIsWeb && (player.state.playing || isSecond && _failedWhilePlaying);
    final pauses = pauseCount;
    _errorCheckTimer?.cancel();
    _errorCheckTimer = Timer(grace, () {
      final stuck = isPlaybackStuck(
        positionAtError: positionAtError,
        position: player.state.position,
        elapsed: grace,
        grace: grace,
      );
      if (_player == player && (player.state.playing || _failedWhilePlaying && pauseCount == pauses) && stuck) {
        _positionAtError = positionAtError;
        _positionSinceError = null;
        setState(lastState.update(error: true, errorMessage: message));
      }
    });
  }

  Future<void> crossfadeToUrl(String url, Duration startPosition, {double? replayGainDb}) async {
    if (!_settings.enableCrossfade || !VideoPlayerSettingsModel.crossfadeSupportedOnCurrentPlatform) {
      await _applyReplayGainSettings(trackGainDb: replayGainDb);
      await loadVideo(url, true, startPosition: startPosition);
      return;
    }

    final oldPlayer = _player;
    if (oldPlayer == null) {
      await loadVideo(url, true, startPosition: startPosition);
      return;
    }
    _finishCrossfade = false;

    const stepMs = 16;
    final steps = math.max(1, _settings.crossfadeDurationMs ~/ stepMs);

    final incomingPlayer = await _createPlayer();
    if (incomingPlayer.platform is mpv.NativePlayer) {
      await (incomingPlayer.platform as dynamic).setProperty('start', '${startPosition.inMilliseconds / 1000}');
    }

    await _applyReplayGainSettings(trackGainDb: replayGainDb, targetPlayer: incomingPlayer);
    _fadeTimer?.cancel();
    _fadeTimer = null;
    await incomingPlayer.setVolume(0.0);
    await incomingPlayer.open(mpv.Media(url), play: true);

    final generation = ++_crossfadeGeneration;
    final fromVolume = oldPlayer.state.volume.clamp(0.0, 100.0);

    bool aborted = false;
    for (var i = 1; i <= steps; i++) {
      if (generation != _crossfadeGeneration) {
        aborted = true;
        break;
      }
      if (_musicPaused || _finishCrossfade) break;
      final progress = i / steps;
      await oldPlayer.setVolume(fromVolume * (1.0 - progress));
      await incomingPlayer.setVolume(_preferredVolume * progress);
      if (i < steps) await Future.delayed(const Duration(milliseconds: stepMs));
    }

    if (aborted || generation != _crossfadeGeneration) {
      incomingPlayer.stop();
      incomingPlayer.dispose();
      return;
    }

    _cancelPlayerStreams();
    _player = incomingPlayer;
    _controller = null;
    _setupPlayerStreams(incomingPlayer);

    _retryTimer?.cancel();
    _retryTimer = null;
    _loadCompleter = null;

    oldPlayer.stop();
    oldPlayer.dispose();

    if (_musicPaused) {
      _fadeTimer?.cancel();
      _fadeTimer = null;
      await incomingPlayer.pause();
    } else {
      await incomingPlayer.setVolume(_preferredVolume);
    }

    setState(
      lastState.update(
        playing: incomingPlayer.state.playing,
        buffering: incomingPlayer.state.buffering,
        position: incomingPlayer.state.position,
        duration: incomingPlayer.state.duration,
        volume: _preferredVolume,
        buffer: incomingPlayer.state.buffer,
        completed: false,
      ),
    );
  }

  @override
  bool get canSendHeaders => !kIsWeb;

  @override
  bool get wantsRelay => kIsWeb;

  @override
  Future<void> loadVideo(
    String url,
    bool play, {
    Duration startPosition = Duration.zero,
    bool isLiveStream = false,
  }) async {
    final taken = takeHeaders();
    // The web player of media_kit takes another way as soon as there is a map, even an empty one.
    final headers = taken.isEmpty ? null : taken;
    _loadCompleter = Completer<void>();
    _firstLoadAttempt = DateTime.now();
    if (kIsWeb) {
      _webSubtitles.clear();
    }
    _errorCheckTimer?.cancel();
    lastState.update(error: false);

    await setStartPosition(startPosition);

    await _player?.open(mpv.Media(url, httpHeaders: headers), play: play);
    // Another channel, or another stream of it, while the screen is open: its video is put in the page again.
    if (kIsWeb && isLiveStream && play) _playThroughMove();

    _retryTimer?.cancel();
    _retryTimer = null;
    if (_player == null) return;

    // Live streams (HLS) report duration == 0 indefinitely, so the
    // duration-based "ready" predicate below never fires and the retry
    // timer would re-open the URL every 5s forever. The HLS player
    // already handles segment fetching internally — no manual reload is
    // useful for live content.
    if (!isLiveStream) {
      _retryTimer = RestartableTimer(_currentRetryDuration, () async {
        await Future.delayed(const Duration(milliseconds: 150));
        if (DateTime.now().isAfter(_firstLoadAttempt.add(_maxRetryDuration))) {
          log("Max retry duration reached, stopping retries.");
          _retryTimer?.cancel();
          _retryTimer = null;
        } else {
          log("Retrying to load video $url");
          await setStartPosition(startPosition);
          await _player?.open(mpv.Media(url, httpHeaders: headers), play: play);
          _retryTimer?.reset();
        }
      });
    }

    // Wait for the player to be ready
    if (_loadCompleter?.isCompleted == false) {
      StreamSubscription? subBuffering;
      StreamSubscription? subDuration;

      void onReady() {
        if (_loadCompleter?.isCompleted == true) return;
        _finishedLoading();
        subBuffering?.cancel();
        subDuration?.cancel();
      }

      subBuffering = _player?.stream.buffering.listen((event) {
        // Live streams have unknown duration (always 0); treat
        // buffering=false alone as ready. VOD must additionally have
        // a positive duration before being considered ready.
        if (event == false && (isLiveStream || (_player?.state.duration ?? Duration.zero) > Duration.zero)) {
          onReady();
        }
      });
      subDuration = _player?.stream.duration.listen((event) {
        if (event > Duration.zero) onReady();
      });
    }

    _loadCompleter?.future.then((value) async {
      // Backup seek in case property didn't work
      if (startPosition != Duration.zero && (_player?.state.position.inSeconds ?? 0) < startPosition.inSeconds - 5) {
        await _player?.seek(startPosition);
      }
    });
    return setState(lastState.update(buffering: true));
  }

  /// Apply ReplayGain normalization for the given [item] before loading it.
  /// Call this before [loadVideo] when starting an audio queue item.
  Future<void> applyReplayGainForItem(ItemBaseModel? item) async {
    final gain = item is AudioModel ? item.normalizationGain : null;
    await _applyReplayGainSettings(trackGainDb: gain != null && gain.isFinite ? gain : null);
  }

  double get _replayGainVolumeOffsetDb {
    return _settings.replayGainVolumeLevel.replayGainOffsetDb;
  }

  Future<void> _applyReplayGainSettings({double? trackGainDb, mpv.Player? targetPlayer}) async {
    final player = targetPlayer ?? _player;
    if (player?.platform is! mpv.NativePlayer) {
      return;
    }

    final nativePlayer = player!.platform as dynamic;

    if (!_settings.enableReplayGain) {
      try {
        await nativePlayer.setProperty('af', '');
      } catch (_) {
        // Best effort clear.
      }
      return;
    }

    final replayGainOffsetDb = clampReplayGainDb(_replayGainVolumeOffsetDb);
    final replayGainFallbackDb = _settings.replayGainVolumeLevel.adjustedReplayGainDb(trackGainDb);

    try {
      await nativePlayer.setProperty('replaygain', 'track');
      await nativePlayer.setProperty('replaygain-clip', 'yes');
      await nativePlayer.setProperty('replaygain-fallback', '$replayGainFallbackDb');
      await nativePlayer.setProperty('replaygain-preamp', '$replayGainOffsetDb');
      await nativePlayer.setProperty('af', '');
      _replayGainFallbackLogged = false;
    } catch (error, stackTrace) {
      if (!_replayGainFallbackLogged) {
        log('ReplayGain unsupported by current mpv backend, falling back to loudnorm. $error\n$stackTrace');
      }
      _replayGainFallbackLogged = true;

      try {
        final gainFilter = ',volume=${replayGainFallbackDb}dB';
        await nativePlayer.setProperty('af', 'format=stereo,loudnorm$gainFilter');
      } catch (fallbackError, fallbackStackTrace) {
        log('Unable to set loudnorm fallback filter. $fallbackError\n$fallbackStackTrace');
      }
    }
  }

  Future<void> setStartPosition(Duration position) async {
    if (_player?.platform is mpv.NativePlayer) {
      await (_player?.platform as dynamic).setProperty('start', '${position.inMilliseconds / 1000}');
    }
  }

  void _finishedLoading() {
    _loadCompleter?.complete();
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  /// Maktep: a browser pauses a video that moves in the page, and the player's screen takes it while it plays: played
  /// again, once. Watched until shortly after the picture is there. [pause] and [stop] call it off.
  void _playThroughMove() {
    final player = _player;
    if (player == null) return;
    _endMoveWatch();
    _moveWatch = player.stream.playing.where((isPlaying) => !isPlaying).listen((_) {
      _endMoveWatch();
      player.play();
    });
    void endSoon() => _moveWatchEnd ??= Timer(const Duration(seconds: 3), _endMoveWatch);
    if (player.state.width != null) {
      endSoon();
    } else {
      _moveWatchPicture = player.stream.width.where((width) => width != null).listen((_) => endSoon());
    }
  }

  void _endMoveWatch() {
    _moveWatchEnd?.cancel();
    _moveWatchEnd = null;
    unawaited(_moveWatchPicture?.cancel());
    _moveWatchPicture = null;
    unawaited(_moveWatch?.cancel());
    _moveWatch = null;
  }

  StreamSubscription<bool>? _moveWatch;
  StreamSubscription<int?>? _moveWatchPicture;
  Timer? _moveWatchEnd;

  @override
  Future<void> open(BuildContext context) async {
    final route = MaterialPageRoute<void>(
      settings: const RouteSettings(name: videoPlayerRouteName),
      builder: (context) => const video_screen.VideoPlayer(),
    );
    playerRoute = route;
    // A live channel opens before the browser has said that it plays: what was asked counts too.
    if (kIsWeb && (isPlaying || lastState.playing)) _playThroughMove();
    await Navigator.of(context, rootNavigator: true).push(route);
    if (identical(playerRoute, route)) {
      playerRoute = null;
    }
  }

  List<mpv.SubtitleTrack> get subTracks => _player?.state.tracks.subtitle ?? [];
  mpv.SubtitleTrack get subtitleTrack => _player?.state.track.subtitle ?? mpv.SubtitleTrack.no();

  List<mpv.AudioTrack> get audioTracks => _player?.state.tracks.audio ?? [];
  mpv.AudioTrack get audioTrack => _player?.state.track.audio ?? mpv.AudioTrack.no();

  void _startPlaybackFade(bool fadingIn) {
    final player = _player;
    if (player == null) return;

    _fadeTimer?.cancel();

    if (!_settings.enablePlayPauseFade) {
      if (fadingIn) {
        player.play();
      } else {
        player.pause();
      }
      return;
    }

    const stepMs = 16;
    final steps = playPauseFadeDuration.inMilliseconds ~/ stepMs;
    final stepSize = _preferredVolume / steps;

    if (fadingIn) player.play();

    _fadeTimer = Timer.periodic(const Duration(milliseconds: stepMs), (timer) {
      final p = _player;
      if (p == null) {
        timer.cancel();
        return;
      }
      if (fadingIn) {
        final next = (p.state.volume + stepSize).clamp(0.0, _preferredVolume);
        p.setVolume(next);
        if (next >= _preferredVolume) timer.cancel();
      } else {
        final next = (p.state.volume - stepSize).clamp(0.0, 100.0);
        p.setVolume(next);
        if (next <= 0.0) {
          timer.cancel();
          p.pause();
        }
      }
    });
  }

  @override
  Future<void> pause() async {
    _endMoveWatch();
    pauseCount++;
    _musicPaused = true;
    setState(lastState.update(playing: false));
    unawaited(_audioSession?.setActive(false));
    _startPlaybackFade(false);
  }

  @override
  Future<void> play() async {
    _musicPaused = false;
    setState(lastState.update(playing: true));
    unawaited(_audioSession?.setActive(true));
    _startPlaybackFade(true);
  }

  @override
  Future<void> playOrPause() async {
    if ((_player?.state.playing ?? lastState.playing) == true) {
      await pause();
    } else {
      await play();
    }
  }

  @override
  Future<void> seek(Duration position) async => _player?.seek(position);

  /// media-kit's real state; [lastState] only mirrors [_musicPaused].
  @override
  bool get isPlaying => _player?.state.playing ?? lastState.playing;

  /// mpv populates `track-list` asynchronously after `open()` returns, so a
  /// selection made right after [loadVideo] (the initial track selection at
  /// playback start) would look up a still-empty list, silently no-op and
  /// leave mpv on its own auto-selected (or sticky previous) track while the
  /// UI shows the Jellyfin selection. Wait (bounded) for real tracks first.
  /// No-op on web: media-kit there never populates internal tracks and only
  /// accepts uri/no/auto tracks anyway.
  Future<void> _waitForTrackList(bool Function() populated) async {
    final player = _player;
    if (kIsWeb || player == null || populated()) return;
    final completer = Completer<void>();
    final subscription = player.stream.tracks.listen((_) {
      if (populated() && !completer.isCompleted) {
        completer.complete();
      }
    });
    try {
      await completer.future.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      // Fall through — callers already treat a missing track as a no-op.
    } finally {
      await subscription.cancel();
    }
  }

  @override
  Future<int> setAudioTrack(AudioStreamModel? model, PlaybackModel playbackModel) async {
    final wantedAudioStream = model ?? playbackModel.defaultAudioStream;
    if (wantedAudioStream == null) return -1;
    if (wantedAudioStream.index == AudioStreamModel.no().index) {
      await _player?.setAudioTrack(mpv.AudioTrack.no());
    } else if (playbackModel is TranscodePlaybackModel) {
      // The server picks the audio track for a transcode; the reload applies it.
      return wantedAudioStream.index;
    } else {
      final index = (playbackModel.audioStreams?.indexOf(wantedAudioStream) ?? -1) - 1;
      if (index >= 0 && !wantedAudioStream.isExternal && playbackModel.playerHandlesTrackSelection) {
        // Wait for the wanted entry specifically, not just "any internal
        // track": mpv keeps `auto` + `no` at the head of the list, so the
        // track we want lands at audioTracks[index + 2]. Settling for the
        // first internal track is what made files with several
        // default-flagged streams start on the wrong one.
        await _waitForTrackList(() => audioTracks.length > index + 2);
      }
      // skip (unlike getRange) never throws if the player was disposed
      // mid-wait and the track list collapsed under us.
      final internalTracks = audioTracks.skip(2).toList();
      final audioTrack = internalTracks.elementAtOrNull(index);
      if (audioTrack != null) {
        await _player?.setAudioTrack(audioTrack);
      } else if (!kIsWeb && !wantedAudioStream.isExternal && playbackModel.playerHandlesTrackSelection) {
        // Nothing was applied and this playback relies on the player for
        // track selection — report the unchanged selection instead of the
        // requested one so the UI keeps showing what is actually playing.
        // Not on web, and not for external streams: there the optimistic
        // index is what makes shouldReload fall back to a server-transcoded
        // stream carrying the requested track.
        log('LibMPV: no mpv audio track for stream ${wantedAudioStream.index}, keeping previous selection');
        return playbackModel.mediaStreams?.defaultAudioStreamIndex ?? -1;
      }
    }
    return wantedAudioStream.index;
  }

  @override
  Future<void> setSpeed(double speed) async => _player?.setRate(speed);

  @override
  Future<int> setSubtitleTrack(SubStreamModel? model, PlaybackModel playbackModel) async {
    if (_player == null) return -1;
    final wantedSubtitle = model ?? playbackModel.defaultSubStream;
    if (kIsWeb) {
      return _setWebSubtitleTrack(wantedSubtitle);
    }
    if (wantedSubtitle == null || wantedSubtitle.index == SubStreamModel.no().index) {
      await _player?.setSubtitleTrack(mpv.SubtitleTrack.no());
      return -1;
    }
    // A non-external subtitle on a transcode is burned in by the server: there is no selectable track, and
    // waiting for one only stalls the caller for the whole `_awaitTrack` timeout before the reload.
    if (playbackModel is TranscodePlaybackModel && !wantedSubtitle.isExternal) {
      return wantedSubtitle.index;
    }
    final index = playbackModel.subStreams?.sublist(1).indexWhere((element) => element.id == wantedSubtitle.id) ?? -1;
    if (index >= 0 && !wantedSubtitle.isExternal && playbackModel.playerHandlesTrackSelection) {
      // See setAudioTrack — wait for subTracks[index + 2] specifically.
      await _waitForTrackList(() => subTracks.length > index + 2);
    }
    final internalTrack = subTracks.skip(2).toList();
    final subTrack = internalTrack.elementAtOrNull(index);
    if (wantedSubtitle.isExternal && wantedSubtitle.url != null && subTrack == null) {
      await _player?.setSubtitleTrack(mpv.SubtitleTrack.uri(wantedSubtitle.url!));
    } else if (subTrack != null) {
      await _player?.setSubtitleTrack(subTrack);
    } else if (!kIsWeb && !wantedSubtitle.isExternal && playbackModel.playerHandlesTrackSelection) {
      // See setAudioTrack — don't report a track the player isn't using.
      // External subs without a stream url (delivery = Encode) rely on the
      // optimistic index to trigger the shouldReload transcode fallback.
      log('LibMPV: no mpv subtitle track for stream ${wantedSubtitle.index}, keeping previous selection');
      return playbackModel.mediaStreams?.defaultSubStreamIndex ?? -1;
    }
    return wantedSubtitle.index;
  }

  /// Text subtitles arrive as External WebVTT ([SubStreamModel.vttUrl]); image ones have no URL and are burned in by
  /// a transcode, which the returned index makes shouldReload request.
  Future<int> _setWebSubtitleTrack(SubStreamModel? wanted) async {
    await _player?.setSubtitleTrack(mpv.SubtitleTrack.no());
    if (wanted == null || wanted.index == SubStreamModel.no().index) {
      _webSubtitles.clear();
      return -1;
    }
    final url = wanted.vttUrl;
    if (url == null || url.isEmpty) {
      _webSubtitles.clear();
      return wanted.index;
    }
    await _webSubtitles.load(url);
    return wanted.index;
  }

  @override
  bool get supportsTrackVerification => !kIsWeb;

  @override
  Future<int?> appliedAudioStreamIndex(PlaybackModel playbackModel) async =>
      mapMpvAudioIdToStreamIndex(await _selectedTrackId('aid'), playbackModel.mediaStreams?.audioStreams ?? []);

  @override
  Future<int?> appliedSubStreamIndex(PlaybackModel playbackModel) async =>
      mapMpvSubIdToStreamIndex(await _selectedTrackId('sid'), playbackModel.mediaStreams?.subStreams ?? []);

  /// Reads mpv's actual `aid`/`sid`. media-kit only mirrors tracks set
  /// through its own API, so this is the only way to observe mpv's own
  /// (auto-selected or sticky) choice.
  Future<String?> _selectedTrackId(String property) async {
    final player = _player;
    if (kIsWeb || player == null || player.platform is! mpv.NativePlayer) return null;
    try {
      return await (player.platform as dynamic).getProperty(property);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> resetTracksToAuto() async {
    // mpv's `aid`/`sid` properties are sticky across file loads. After a
    // VOD playback that pinned a specific index, switching to a live
    // stream that lacks that index leaves audio silent. Reset to auto
    // so mpv picks the embedded default track. Skip on web — media-kit
    // there only accepts AudioTrack.uri / SubtitleTrack.uri.
    if (kIsWeb) return;
    await _player?.setAudioTrack(mpv.AudioTrack.auto());
    await _player?.setSubtitleTrack(mpv.SubtitleTrack.auto());
  }

  @override
  Future<void> addToPlaylist(String url) async => _player?.add(mpv.Media(url));

  @override
  Future<void> removeFromPlaylist(int index) async => _player?.remove(index);

  @override
  Future<void> playerNext() async => _player?.next();

  @override
  Future<void> playerPrevious() async => _player?.previous();

  @override
  Stream<int> get playlistIndexStream => _playlistIndexController.stream;

  int get playlistIndex => _player?.state.playlist.index ?? 0;

  @override
  Future<void> stop() async {
    _endMoveWatch();
    _errorCheckTimer?.cancel();
    lastState.update(error: false);
    unawaited(_audioSession?.setActive(false));
    return _player?.stop();
  }

  @override
  Future<Uint8List?> takeScreenshot() async {
    return _player?.screenshot(format: "image/png", includeLibassSubtitles: true);
  }

  @override
  Widget? videoWidget(Key key, BoxFit fit) => _controller == null
      ? null
      : Video(
          key: key,
          controller: _controller!,
          wakelock: false,
          fill: Colors.transparent,
          fit: fit,
          subtitleViewConfiguration: const SubtitleViewConfiguration(visible: false),
          controls: NoVideoControls,
        );

  @override
  Widget? subtitles(bool showOverlay, {GlobalKey? controlsKey}) => _controller == null
      ? null
      : kIsWeb
      ? _webSubtitles.widget(
          positionStream: _controller!.player.stream.position,
          showOverlay: showOverlay,
          controlsKey: controlsKey,
        )
      : _VideoSubtitles(
          controller: _controller!,
          showOverlay: showOverlay,
          controlsKey: controlsKey,
          internalRenderer: _internalSubtitleRenderer,
        );

  static bool _needsInternalRenderer(String codec) {
    final value = codec.toLowerCase();
    return const ['ass', 'ssa', 'pgs', 'dvd', 'vobsub', 'dvb', 'xsub'].any(value.contains);
  }

  @override
  Future<void> shiftSubtitleOffset(Duration offset) async {
    if (kIsWeb) {
      _webSubtitles.shift(offset);
      return;
    }
    if (_player?.platform is! mpv.NativePlayer) return;

    _subtitleOffset += offset;
    final nativePlayer = _player!.platform as dynamic;
    await nativePlayer.setProperty('sub-delay', (_subtitleOffset.inMilliseconds / 1000).toStringAsFixed(3));
  }

  @override
  void applySubtitleSettings(SubtitleSettingsModel settings) {
    if (kIsWeb) {
      _webSubtitles.applySettings(settings);
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    _fadeTimer?.cancel();
    _preferredVolume = volume.clamp(0.0, 100.0);
    await _player?.setVolume(_preferredVolume);
  }

  @override
  Future<void> loop(bool loop) => setLoopFile(loop);
}

class _VideoSubtitles extends ConsumerStatefulWidget {
  final VideoController controller;
  final bool showOverlay;
  final GlobalKey? controlsKey;
  final ValueListenable<bool> internalRenderer;

  const _VideoSubtitles({
    required this.controller,
    required this.internalRenderer,
    this.showOverlay = false,
    this.controlsKey,
  });

  @override
  _VideoSubtitlesState createState() => _VideoSubtitlesState();
}

class _VideoSubtitlesState extends ConsumerState<_VideoSubtitles> {
  late List<String> subtitle;
  String _cachedSubtitleText = '';
  List<String>? _lastSubtitleList;
  StreamSubscription<List<String>>? subscription;

  double? _cachedMenuHeight;

  @override
  void initState() {
    super.initState();
    subtitle = widget.controller.player.state.subtitle;
    widget.internalRenderer.addListener(_onRendererChanged);
    subscription = widget.controller.player.stream.subtitle.listen((value) {
      if (mounted) {
        setState(() {
          subtitle = value;
          _lastSubtitleList = null;
        });
      }
    });
  }

  void _onRendererChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    subscription?.cancel();
    widget.internalRenderer.removeListener(_onRendererChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _measureMenuHeight();

    final settings = ref.watch(subtitleSettingsProvider);
    final padding = MediaQuery.paddingOf(context);

    if (!const ListEquality().equals(subtitle, _lastSubtitleList)) {
      _lastSubtitleList = List<String>.from(subtitle);
      _cachedSubtitleText = subtitle.where((line) => line.trim().isNotEmpty).map((line) => line.trim()).join('\n');
    }

    final text = _cachedSubtitleText;

    final isLibassEnabled = widget.controller.player.platform?.configuration.libass ?? false;

    if (text.isEmpty || (isLibassEnabled && widget.internalRenderer.value)) {
      return const SizedBox.shrink();
    }

    final offset = SubtitlePositionCalculator.calculateOffset(
      settings: settings,
      showOverlay: widget.showOverlay,
      screenHeight: MediaQuery.sizeOf(context).height,
      menuHeight: _cachedMenuHeight,
    );

    return SubtitleText(subModel: settings, padding: padding, offset: offset, text: text);
  }

  void _measureMenuHeight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.controlsKey == null) return;

      final RenderBox? renderBox = widget.controlsKey?.currentContext?.findRenderObject() as RenderBox?;
      final newHeight = renderBox?.size.height;

      if (newHeight != _cachedMenuHeight && newHeight != null) {
        setState(() {
          _cachedMenuHeight = newHeight;
        });
      }
    });
  }
}
