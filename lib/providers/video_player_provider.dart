import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path/path.dart' as p;

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/jellybot/live_tv_channels.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/media_playback_model.dart';
import 'package:fladder/models/playback/playback_error.dart';
import 'package:fladder/models/playback/live_tv_playback_model.dart';
import 'package:fladder/models/playback/offline_playback_model.dart';
import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/models/playback/playback_queue_state.dart';
import 'package:fladder/models/playback/tv_playback_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/models/syncplay/syncplay_models.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/providers/live_tv_native.dart';
import 'package:fladder/providers/live_tv_opening_provider.dart';
import 'package:fladder/providers/low_resource_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/settings/video_player_settings_provider.dart';
import 'package:fladder/providers/syncplay/buffering_report_debouncer.dart';
import 'package:fladder/providers/syncplay/syncplay_provider.dart';
import 'package:fladder/providers/track_preferences_provider.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/src/video_player_helper.g.dart' show PlaybackChangeSource, SyncPlayCommandType;
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/wrappers/media_control_wrapper.dart';

final mediaPlaybackProvider = StateProvider<MediaPlaybackModel>((ref) => MediaPlaybackModel());

final playBackModel = StateProvider<PlaybackModel?>((ref) => null);

final isVideoPlayerRouteOpenProvider = StateProvider<bool>((ref) => false);

final videoPlayerProvider = StateNotifierProvider<VideoPlayerNotifier, MediaControlsWrapper>((ref) {
  final videoPlayer = VideoPlayerNotifier(ref);
  videoPlayer.init();
  return videoPlayer;
});

class VideoPlayerNotifier extends StateNotifier<MediaControlsWrapper> {
  VideoPlayerNotifier(this.ref) : super(MediaControlsWrapper(ref: ref));

  final Ref ref;

  List<StreamSubscription> subscriptions = [];

  late final mediaState = ref.read(mediaPlaybackProvider.notifier);

  MediaPlaybackModel get playbackState => ref.read(mediaPlaybackProvider);

  bool _syncPlayAction = false;

  /// True while [loadPlaybackItem] loads media for a SyncPlay flow; the buffering listener must not
  /// auto-report then, because the load itself owes the server exactly one Ready.
  bool _isLoadingForSyncPlay = false;

  /// Where the position stood when `errorPlaying` was raised. Null when nothing can recover (no playable
  /// media), so only the next load clears it.
  Duration? _errorPosition;

  /// The last position seen since the error that differs from [_errorPosition]; forward progress from it clears
  /// the flag.
  Duration? _positionSinceError;

  /// Holds a load failure back for [playbackErrorGrace]: the video may be playing already (a failed track
  /// switch or volume call after open), and a playing video never gets the error card.
  Timer? _loadErrorTimer;

  /// Cooldown period after SyncPlay command during which we don't auto-report ready
  static const _syncPlayCooldown = Duration(milliseconds: 500);

  /// Debounces spontaneous buffering before it is reported to the group; recreated on every [init].
  BufferingReportDebouncer? _bufferingDebouncer;

  /// Kept so a re-[init] does not stack native-overlay listeners. A stream subscription, not `ref.listen`:
  /// listening to `syncPlayProvider` would make this provider its dependent, and the SyncPlay controller
  /// reads `videoPlayerProvider` back, which trips Riverpod's circular-dependency assertion in debug builds.
  StreamSubscription<SyncPlayState>? _syncPlayStateSubscription;
  SyncPlayCommandType _lastNativeOverlayType = SyncPlayCommandType.none;

  /// Bumped by everything that pauses or stops the player so a running [_playUntilPlaying] loop gives up.
  int _playGeneration = 0;

  bool _isRenewingLive = false;
  Stopwatch? _sinceLiveRenewal;

  /// Bumped by each load, so that [_watchStart] gives up on the one before.
  int _loads = 0;

  bool get _isSyncPlayActive => ref.read(isSyncPlayActiveProvider);

  bool get _isReloading => ref.read(syncPlayProvider.select((s) => s.correctionState.playerIsBuffering));

  bool get _inSyncPlayCooldown {
    final lastCommandTime = ref.read(syncPlayProvider.select((s) => s.lastCommandTime));
    if (lastCommandTime == null) {
      return false;
    }
    return DateTime.now().toUtc().difference(lastCommandTime) < _syncPlayCooldown;
  }

  /// The wrapper's last frame, never the throttled provider copy (1 s steps, frozen while paused):
  /// SyncPlay reports must sit inside the server's 500 ms tolerance.
  Duration get _livePosition => state.lastState?.position ?? playbackState.position;

  /// The backend's real playing state: on media-kit the wrapper's `playing` flag is only the requested one.
  bool get _livePlaying => state.isPlayerPlaying;

  @override
  void dispose() {
    for (final s in subscriptions) {
      s.cancel();
    }
    subscriptions.clear();
    _loadErrorTimer?.cancel();
    _syncPlayStateSubscription?.cancel();
    _bufferingDebouncer?.dispose();
    super.dispose();
  }

  /// media-kit sometimes drops the first `play()` after a paused `open()` or a reload, and in a group the
  /// server's Unpause is the only thing that starts this device, so re-issue until the backend really plays.
  Future<void> _playUntilPlaying() async {
    final generation = ++_playGeneration;
    await state.play();
    for (var attempt = 0; attempt < 12; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (generation != _playGeneration || !state.hasPlayer || _livePlaying) {
        return;
      }
      await state.play();
    }
    developer.log('SyncPlay: player still not playing after repeated play() calls');
  }

  void applySettingsChanged(VideoPlayerSettingsModel settings) {
    final currentItem = ref.read(playBackModel)?.item;
    if (currentItem != null) {
      state.applyReplayGain(currentItem, settings: settings);
    }
  }

  Future<void> init() async {
    _playGeneration++;
    await state.stop();
    await state.dispose();
    await state.init();

    for (final s in subscriptions) {
      s.cancel();
    }
    subscriptions.clear();

    _bufferingDebouncer?.dispose();
    _bufferingDebouncer = BufferingReportDebouncer(
      onBuffering: () => ref.read(syncPlayProvider.notifier).reportBuffering(),
      onReady: () => ref.read(syncPlayProvider.notifier).reportReady(isPlaying: _livePlaying),
    );

    final subscription = state.stateStream.listen((value) {
      // The native tag says which action the frame carries, so a seek that drops ExoPlayer into buffering
      // (playing -> false on the same frame) is never mistaken for a pause.
      switch (value.changeSource) {
        case PlaybackChangeSource.userPlayPause:
          if (value.playing != playbackState.playing) {
            if (value.playing) {
              userPlay();
            } else {
              userPause();
            }
          }
          break;
        case PlaybackChangeSource.userSeek:
          // Do not seek on live streams (Jellybot live TV); they have no seek.
          if (ref.read(playBackModel)?.isLiveStream != true) {
            userSeek(value.position);
          }
          break;
        case PlaybackChangeSource.syncplay:
        case PlaybackChangeSource.none:
        case null:
          break;
      }
      // Playing before buffering: the Ready sent when a stall ends must carry the current playing flag.
      updatePlaying(value.playing);
      updateBuffering(value.buffering);
      updateBuffer(value.buffer);
      updatePosition(value.position);
      updateDuration(value.duration);
      // The video is ready once it stops buffering with a duration, or plays (live streams have none).
      if (playbackState.preparing && !value.buffering && (value.duration > Duration.zero || value.playing)) {
        mediaState.update((state) => state.copyWith(preparing: false));
      }
      // The wrapper raises `error` only once its grace period passed without progress. The flag clears again
      // on forward progress while playing (a seek alone keeps it); an unrecoverable load failure (no
      // _errorPosition) waits for the next load.
      if (value.error && !playbackState.errorPlaying) {
        if (ref.read(playBackModel) case final LiveTvPlaybackModel live) {
          unawaited(_onLiveError(live, playbackErrorReasonOf(value.errorMessage), value.position));
        } else {
          _raiseError(playbackErrorReasonOf(value.errorMessage), position: value.position);
        }
      } else if (playbackState.errorPlaying && !value.error && _errorPosition != null) {
        final recovered = hasPlaybackRecovered(
          previousPosition: _positionSinceError,
          position: value.position,
          playing: value.playing,
          buffering: value.buffering,
        );
        if (value.position != _errorPosition) {
          _positionSinceError = value.position;
        }
        if (recovered) {
          _errorPosition = null;
          mediaState.update((state) => state.copyWith(errorPlaying: false));
        }
      }
    });

    subscriptions.add(subscription);

    _registerSyncPlayCallbacks();

    _setupSyncPlayStateListener();
  }

  void _setupSyncPlayStateListener() {
    _syncPlayStateSubscription?.cancel();
    _lastNativeOverlayType = SyncPlayCommandType.none;
    _syncPlayStateSubscription = ref
        .read(syncPlayProvider.notifier)
        .controller
        .stateStream
        .listen(_forwardNativeOverlay);
  }

  /// Pushed right before the native activity opens so it does not wait for the next state change.
  void refreshNativeOverlay() {
    _lastNativeOverlayType = SyncPlayCommandType.none;
    _forwardNativeOverlay(ref.read(syncPlayProvider), force: true);
  }

  /// Same resolution as the Flutter overlay, so the native activity shows the group's Waiting state too.
  void _forwardNativeOverlay(SyncPlayState syncState, {bool force = false}) {
    if (!state.isNativePlayerActive) {
      _lastNativeOverlayType = SyncPlayCommandType.none;
      return;
    }
    final type = switch (resolveSyncPlayOverlay(syncState)) {
      SyncPlayOverlay.command => _toSyncPlayCommandType(syncState.processingCommandType),
      SyncPlayOverlay.waiting => SyncPlayCommandType.waiting,
      SyncPlayOverlay.switching || SyncPlayOverlay.none => SyncPlayCommandType.none,
    };
    if (!force && type == _lastNativeOverlayType) {
      return;
    }
    _lastNativeOverlayType = type;
    state.updateSyncPlayCommandState(type != SyncPlayCommandType.none, type);
  }

  SyncPlayCommandType _toSyncPlayCommandType(SyncPlayCommand? commandType) {
    return switch (commandType) {
      SyncPlayCommand.pause => SyncPlayCommandType.pause,
      SyncPlayCommand.unpause => SyncPlayCommandType.unpause,
      SyncPlayCommand.seek => SyncPlayCommandType.seek,
      SyncPlayCommand.stop => SyncPlayCommandType.stop,
      null => SyncPlayCommandType.none,
    };
  }

  void setReloading(bool value, {bool reportToSyncPlay = true}) {
    ref.read(syncPlayProvider.notifier).setPlayerBufferingState(value);
    if (value && _isSyncPlayActive && reportToSyncPlay) {
      ref.read(syncPlayProvider.notifier).reportBuffering();
    }
  }

  void _registerSyncPlayCallbacks() {
    ref
        .read(syncPlayProvider.notifier)
        .registerPlayer(
          onPlay: () async {
            _syncPlayAction = true;
            ref.read(syncPlayProvider.notifier).markCommandExecuted();
            try {
              await _playUntilPlaying();
            } finally {
              _syncPlayAction = false;
            }
          },
          onPause: () async {
            _syncPlayAction = true;
            _playGeneration++;
            ref.read(syncPlayProvider.notifier).markCommandExecuted();
            await state.pause();
            _syncPlayAction = false;
          },
          onSeek: (positionTicks) async {
            _syncPlayAction = true;
            ref.read(syncPlayProvider.notifier).markCommandExecuted();
            final position = Duration(microseconds: positionTicks ~/ 10);
            await state.seek(position);
            _syncPlayAction = false;
          },
          onSeekRequested: (positionTicks) async {
            // Report buffering without forcing local buffering state, or the command handler can get stuck waiting.
            ref.read(syncPlayProvider.notifier).reportBuffering();
          },
          onStop: () async {
            // Group went idle: end playback and leave the player screen.
            _syncPlayAction = true;
            ref.read(syncPlayProvider.notifier).markCommandExecuted();
            await stopAndClosePlayer();
            ref.read(syncPlayProvider.notifier).resetCorrectionState(reason: 'stop_command');
            _syncPlayAction = false;
          },
          onSetSpeed: (speed) async {
            await state.setSpeed(speed);
          },
          getPositionTicks: () => secondsToTicks(_livePosition.inMilliseconds / 1000),
          isPlaying: () => _livePlaying,
          isBuffering: () => _isReloading || playbackState.buffering,
          // ExoPlayer supports setPlaybackSpeed; SpeedToSync avoids SkipToSync, which triggers STATE_BUFFERING
          // and amplifies into a post-Unpause buffer cycle on Android-TV. The TV web backends only play at 1.0, so
          // they correct by seeking.
          hasPlaybackRate: () => state.supportsFractionalSpeed,
        );
  }

  /// The command handler owns the Buffering/Ready exchange while a command is in flight.
  bool get _isSyncPlayCommandInFlight => ref.read(syncPlayProvider.select((s) => s.isProcessingCommand));

  Future<void> updateBuffering(bool event) async {
    final oldState = playbackState;
    if (oldState.buffering == event) {
      return;
    }

    mediaState.update((state) => state.copyWith(buffering: event));

    // A stall is only fed to the debouncer when nothing else owns the Buffering/Ready exchange; the end
    // of a stall is always fed. Read the reload flag before `setPlayerBufferingState` mutates the state.
    if (!_isSyncPlayActive) {
      _bufferingDebouncer?.reset();
      return;
    }
    final ownedElsewhere = _syncPlayAction || _inSyncPlayCooldown || _isReloading || _isSyncPlayCommandInFlight;
    ref.read(syncPlayProvider.notifier).setPlayerBufferingState(event);
    if (event) {
      if (!ownedElsewhere && !_isLoadingForSyncPlay) {
        _bufferingDebouncer?.update(true);
      }
    } else {
      _bufferingDebouncer?.update(false);
    }
  }

  Future<void> updateBuffer(Duration buffer) async {
    if ((playbackState.buffer - buffer).inSeconds.abs() < 1) return;
    mediaState.update((state) => state.copyWith(buffer: buffer));
  }

  Future<void> updateDuration(Duration duration) async {
    if ((playbackState.duration - duration).inSeconds.abs() < 1) return;
    mediaState.update((state) => state.copyWith(duration: duration));
  }

  Future<void> updatePlaying(bool event) async {
    final currentState = playbackState;
    if (!state.hasPlayer || currentState.playing == event) return;
    if (currentState.state == VideoPlayerState.disposed) return;
    mediaState.update((state) => state.copyWith(playing: event));
    ref.read(playBackModel)?.updatePlaybackPosition(currentState.position, event, ref);
  }

  Future<void> updatePosition(Duration event) async {
    if (!state.hasPlayer) {
      return;
    }
    if (playbackState.playing == false) {
      return;
    }
    final currentState = playbackState;
    if (currentState.state == VideoPlayerState.disposed) return;

    // Every tick feeds drift estimation; the controller throttles the actual corrections.
    if (_isSyncPlayActive) {
      ref
          .read(syncPlayProvider.notifier)
          .updatePlaybackDrift(
            currentPositionTicks: secondsToTicks(event.inMilliseconds / 1000),
            at: DateTime.now().toUtc(),
          );
    }

    final currentPosition = currentState.position;

    if ((currentPosition - event).inSeconds.abs() < 1) {
      return;
    }

    final position = event;

    final lastPosition = currentState.lastPosition;
    final diff = (position.inMilliseconds - lastPosition.inMilliseconds).abs();

    if (diff > const Duration(seconds: 10).inMilliseconds) {
      mediaState.update((value) => value.copyWith(position: event, lastPosition: position));
      ref.read(playBackModel)?.updatePlaybackPosition(position, playbackState.playing, ref);
    } else {
      mediaState.update((value) => value.copyWith(position: event));
    }
  }

  Future<bool> loadPlaybackItem(
    PlaybackModel model,
    Duration startPosition, {
    bool waitForSyncPlayCommand = true,
  }) async {
    _loads++;
    // A play loop started for the previous item must not start the new one ahead of the group's Unpause.
    _playGeneration++;
    _errorPosition = null;
    _loadErrorTimer?.cancel();
    final oldPlaybackModel = ref.read(playBackModel);

    // Maktep: a new item starts a fresh manual-subtitle-override session.
    if (oldPlaybackModel?.item.id != model.item.id) {
      ref.read(manualSubtitleOverrideProvider.notifier).reset();
    }

    if (_isSyncPlayActive) {
      // Null the model before state.stop() so its delayed Playing/Stopped report is suppressed; media-kit's
      // open() replaces the media in place, so an in-route reload needs no explicit stop.
      ref.read(playBackModel.notifier).update((_) => null);
    }
    oldPlaybackModel?.dispose();

    _bufferingDebouncer?.reset();
    ref.read(syncPlayProvider.notifier).setPlayerBufferingState(true);

    final reportingForSyncPlay = _isSyncPlayActive && waitForSyncPlayCommand;
    // The local player is at 0 here, so pass the load position to the SyncPlay reports explicitly or the
    // server finds us outside its 500 ms tolerance and answers with a corrective Seek.
    final loadPositionTicks = startPosition.inMicroseconds * 10;
    if (reportingForSyncPlay) {
      _isLoadingForSyncPlay = true;
      // Awaited: the server handles requests in arrival order, and a fast load (an item starting at 00:00)
      // let the Ready below overtake this Buffering, leaving the session marked buffering with no Ready to
      // follow and the whole group stuck in Waiting.
      await ref.read(syncPlayProvider.notifier).reportBuffering(positionTicks: loadPositionTicks);
    }

    final useMinimizedPlayer =
        model.item.type == FladderItemType.audio || model.mediaStreams?.videoStreams.isEmpty == true;

    try {
      await state.stop(keepMediaSession: true);
      ref.read(playbackRateProvider.notifier).state = 1.0;
      ref.read(subtitleTimingOffsetProvider.notifier).state = Duration.zero; //reset subtitle offset on new video
      final effectiveStartPosition = await model.resolvedStartPosition(startPosition);
      mediaState.update(
        (state) => state.copyWith(
          state: useMinimizedPlayer ? VideoPlayerState.minimized : VideoPlayerState.fullScreen,
          buffering: true,
          errorPlaying: false,
          preparing: true,
          preparingItem: model.item,
          skippedSegments: {},
          position: effectiveStartPosition,
          lastPosition: effectiveStartPosition,
        ),
      );

      final media = model.media;
      PlaybackModel? newPlaybackModel = model;

      if (media == null) {
        ref.read(syncPlayProvider.notifier).setPlayerBufferingState(false);
        // Nothing to play: the server gave no stream for this item, so there is no progress to wait for.
        _raiseError(PlaybackErrorReason.server);
        if (reportingForSyncPlay) {
          unawaited(
            ref.read(syncPlayProvider.notifier).reportReady(isPlaying: false, positionTicks: loadPositionTicks),
          );
        }
        return false;
      }

      // No auto-play during a SyncPlay load: the server's Unpause drives playback for the group.
      await state.loadVideo(model, effectiveStartPosition, !reportingForSyncPlay);
      await state.setVolume(ref.read(videoPlayerSettingsProvider).volume);

      if (model.isLiveStream) {
        // Live streams (Jellybot Live TV) carry no separate selectable audio/subtitle tracks. setAudioTrack(null)
        // would drive AudioTrack.no() (rejected on web, silences audio elsewhere), but mpv's aid/sid are sticky so
        // a prior VOD's pinned index would carry over. Reset both to auto so mpv picks the embedded default.
        await state.resetTracksToAuto();
      } else {
        await state.setAudioTrack(null, model);
        await state.setSubtitleTrack(null, model);
      }
      ref.read(playBackModel.notifier).update((state) => newPlaybackModel);

      ref
          .read(mediaPlaybackProvider.notifier)
          .update(
            (state) => state.copyWith(
              state: useMinimizedPlayer ? VideoPlayerState.minimized : VideoPlayerState.fullScreen,
              buffering: true,
              errorPlaying: false,
              skippedSegments: {},
            ),
          );

      if (!reportingForSyncPlay) {
        await state.play();
        unawaited(_watchStart(newPlaybackModel, effectiveStartPosition));
      } else {
        // Report the requested position with isPlaying=false: the server only corrects a paused client whose
        // position is off by more than 500 ms, which keeps keyframe-bound media inside the window.
        await ref.read(syncPlayProvider.notifier).reportReady(isPlaying: false, positionTicks: loadPositionTicks);
      }
      if (newPlaybackModel.playerHandlesTrackSelection) {
        unawaited(_verifyAppliedTracks(newPlaybackModel));
      }
      return true;
    } catch (e, stackTrace) {
      ref.read(syncPlayProvider.notifier).setPlayerBufferingState(false);
      _raiseLoadErrorAfterGrace(playbackErrorReasonOf(e.toString()));
      // Tell the group we recovered so the server doesn't keep everyone paused waiting on us.
      if (reportingForSyncPlay) {
        unawaited(ref.read(syncPlayProvider.notifier).reportReady(isPlaying: false, positionTicks: loadPositionTicks));
      }
      developer.log('loadPlaybackItem failed: $e\n$stackTrace');
      return false;
    } finally {
      _isLoadingForSyncPlay = false;
    }
  }

  /// A server that stopped answering would leave the player waiting for a minute. The copy on the device takes over;
  /// without one the error card shows. A stream that is only slow is left alone. Not in a SyncPlay group, whose
  /// members load together.
  Future<void> _watchStart(PlaybackModel model, Duration startPosition) async {
    final load = _loads;
    bool isWaiting() =>
        mounted &&
        load == _loads &&
        ref.read(playBackModel) != null &&
        !playbackState.errorPlaying &&
        // Android's own player never gives a duration, and waits a hair past the start.
        (state.lastState?.duration ?? Duration.zero) == Duration.zero &&
        (state.lastState?.buffer ?? Duration.zero) < startPosition + const Duration(seconds: 1) &&
        _livePosition < startPosition + const Duration(seconds: 1);

    if (model is OfflinePlaybackModel || model is TvPlaybackModel || model.isLiveStream || _isSyncPlayActive) {
      return;
    }
    final helper = ref.read(playbackModelHelper);
    do {
      await Future<void>.delayed(helper.serverPatience);
      if (!isWaiting()) {
        return;
      }
    } while (await helper.serverAnswers());
    final copy = await helper.copyOnDevice(model);
    if (!isWaiting()) {
      return;
    }
    if (copy != null) {
      await loadPlaybackItem(copy, startPosition);
    } else if (state.isNativePlayerActive) {
      // Android's own player screen, on TV, would hide the card.
      await stopAndClosePlayer();
      await state.closeNativePlayer();
      if (ref.read(localizationContextProvider)?.localized.notOnDeviceOffline case final message?) {
        FladderSnack.show(message, duration: const Duration(seconds: 5));
      }
    } else {
      _raiseError(PlaybackErrorReason.network, position: _livePosition);
    }
  }

  /// [position] set: the flag clears once playback moves away from it. Null: only the next load clears it.
  void _raiseError(PlaybackErrorReason reason, {Duration? position}) {
    _loadErrorTimer?.cancel();
    _errorPosition = position;
    _positionSinceError = null;
    mediaState.update(
      (state) => state.copyWith(errorPlaying: true, errorReason: reason, buffering: false, preparing: false),
    );
  }

  /// A live link lasts about two hours: a dead one is asked again once before the error shows.
  Future<void> _onLiveError(LiveTvPlaybackModel live, PlaybackErrorReason reason, Duration position) async {
    if (_isRenewingLive) {
      return;
    }
    final last = _sinceLiveRenewal;
    if (ref.read(liveTvOpeningProvider) == null && (last == null || last.elapsed > FladderConfig.liveTvRenewalPause)) {
      _sinceLiveRenewal = Stopwatch()..start();
      _isRenewingLive = true;
      mediaState.update((state) => state.copyWith(buffering: true));
      try {
        final opened = await ref.read(liveTvOpeningProvider.notifier).open(live.channel, died: true);
        if (opened == LiveTvOpened.playing || opened == LiveTvOpened.superseded) {
          return;
        }
      } finally {
        _isRenewingLive = false;
      }
    }
    if (!mounted || ref.read(playBackModel) != live) {
      return;
    }
    if (state.isNativePlayerActive) {
      // Android's own player screen, on TV, would hide the card.
      await stopAndClosePlayer();
      await state.closeNativePlayer();
      if (ref.read(localizationContextProvider)?.localized.liveTvChannelUnavailable case final message?) {
        FladderSnack.show(message);
      }
    } else {
      _raiseError(reason, position: position);
    }
  }

  void _raiseLoadErrorAfterGrace(PlaybackErrorReason reason) {
    final positionAtError = _livePosition;
    _loadErrorTimer?.cancel();
    // The next load cancels this timer; a player closed meanwhile has nothing to show the card on.
    _loadErrorTimer = Timer(playbackErrorGrace, () {
      if (!mounted || playbackState.state == VideoPlayerState.disposed) {
        return;
      }
      if (isPlaybackStuck(positionAtError: positionAtError, position: _livePosition, elapsed: playbackErrorGrace)) {
        _raiseError(reason, position: positionAtError);
      }
    });
  }

  Future<bool> loadAudioPlaybackItem(
    PlaybackModel model,
    List<ItemBaseModel> queue,
    int currentIndex,
    Duration startPosition,
  ) async {
    final currentPlayerState = ref.read(mediaPlaybackProvider).state;
    final keepFullScreenLayout = currentPlayerState == VideoPlayerState.fullScreen;
    final playbackSettings = ref.read(mediaPlaybackProvider);

    final initializedQueueState = PlaybackQueueState.fromQueue(
      queue,
      initialItemId: queue[currentIndex.clamp(0, queue.length - 1)].id,
      shuffleEnabled: playbackSettings.shuffleEnabled,
      repeatMode: playbackSettings.repeatMode,
    );
    final queuedModel = model.updatePlaybackQueue(initializedQueueState);
    _playGeneration++;
    final effectiveStartPosition = await queuedModel.resolvedStartPosition(startPosition);

    ref.read(playBackModel.notifier).update((state) => queuedModel);
    ref.read(playbackRateProvider.notifier).state = 1.0;

    mediaState.update(
      (state) => state.copyWith(
        state: keepFullScreenLayout ? VideoPlayerState.fullScreen : VideoPlayerState.minimized,
        buffering: true,
        errorPlaying: false,
        skippedSegments: {},
        duration: queuedModel.item.overview.runTime ?? Duration.zero,
      ),
    );

    await state.loadAudioQueue(queue, currentIndex, effectiveStartPosition, true);
    await state.setVolume(ref.read(videoPlayerSettingsProvider).volume);

    mediaState.update(
      (state) => state.copyWith(
        buffering: false,
        playing: true,
        position: effectiveStartPosition,
        duration: queuedModel.item.overview.runTime ?? Duration.zero,
      ),
    );
    return true;
  }

  Future<void> reorderAudioQueueSection(AudioQueueSection section, int oldIndex, int newIndex) async {
    await state.reorderAudioQueueSection(section, oldIndex, newIndex);
  }

  Future<void> addToTemporaryQueue(List<ItemBaseModel> items) async {
    if (items.isEmpty) return;
    if (ref.read(playBackModel) == null) {
      final model = await ref.read(playbackModelHelper).createPlaybackModel(null, items.first, libraryQueue: items);
      if (model != null) await loadAudioPlaybackItem(model, items, 0, Duration.zero);
      return;
    }
    await state.addToTemporaryQueue(items);
  }

  Future<void> clearTemporaryQueue() async {
    state.clearTemporaryQueue();
  }

  Future<void> removeAudioQueueItem(ItemBaseModel item) async {
    await state.removeAudioQueueItem(item.id);
  }

  Future<void> removeAudioQueueSectionItem(AudioQueueSection section, int sectionIndex) async {
    await state.removeAudioQueueSectionItem(section, sectionIndex);
  }

  Future<void> playAudioQueueItem(ItemBaseModel item) async {
    if (ref.read(playBackModel) == null) return;
    await state.jumpToQueueItem(item);
  }

  Future<void> openPlayer(BuildContext context) async {
    if (ref.read(lowResourceModeProvider)) PaintingBinding.instance.imageCache.clear();
    // The native activity has no Flutter route, so its route-open flag is maintained here.
    if (state.isNativePlayerActive) {
      ref.read(isVideoPlayerRouteOpenProvider.notifier).state = true;
      refreshNativeOverlay();
    }
    return state.openPlayer(context);
  }

  /// After a load where the player applies track selection itself
  /// (direct/offline playback), compare the model's selection with the
  /// tracks mpv actually ended up using — mpv auto-selects by its own rules
  /// when our selection couldn't be applied — and reconcile the model so
  /// the UI reflects reality instead of the request.
  Future<void> _verifyAppliedTracks(PlaybackModel model) async {
    if (!state.supportsTrackVerification) {
      return;
    }
    // Wait (bounded) for the new media to be loaded — buffering done and
    // duration known; playback may legitimately still be paused (e.g. a
    // SyncPlay load holding for Unpause). mpv's aid/sid stay 'auto' until
    // the file is loaded.
    for (var attempt = 0; attempt < 40; attempt++) {
      if (!identical(ref.read(playBackModel), model)) return;
      if (!playbackState.buffering && playbackState.duration > Duration.zero) break;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }

    final current = ref.read(playBackModel);
    if (current == null || !identical(current, model)) return;
    final streams = current.mediaStreams;
    if (streams == null) return;

    final actualAudio = await state.appliedAudioStreamIndex(current);
    final actualSub = await state.appliedSubStreamIndex(current);

    final audioChanged = actualAudio != null && actualAudio != (streams.defaultAudioStreamIndex ?? -1);
    final subChanged = actualSub != null && actualSub != (streams.defaultSubStreamIndex ?? -1);
    if (!audioChanged && !subChanged) return;

    developer.log(
      'Track selection drift — reconciling UI with player '
      '(audio: ${streams.defaultAudioStreamIndex} -> $actualAudio, '
      'subtitle: ${streams.defaultSubStreamIndex} -> $actualSub)',
    );
    final reconciled = current.updateMediaStreams(
      streams.copyWith(
        defaultAudioStreamIndex: audioChanged ? actualAudio : null,
        defaultSubStreamIndex: subChanged ? actualSub : null,
      ),
    );
    // Only swap the model if playback hasn't moved on in the meantime.
    ref.read(playBackModel.notifier).update((state) => identical(state, current) ? reconciled : state);
  }

  /// Plays the link in [channel]. `LiveTvOpening` asks for it first: open channels there.
  Future<bool> playLiveTvChannel(LiveTvChannelDto channel, {Map<String, String> headers = const {}}) async {
    if (channel.streamUrl == null || channel.streamUrl!.isEmpty) {
      return false;
    }

    final logo = channel.iconUrl ?? '';
    // Create a minimal ItemBaseModel for the Live TV channel
    final item = ItemBaseModel(
      id: channel.id ?? 'live-tv-${DateTime.now().millisecondsSinceEpoch}',
      name: liveTvDisplayName(channel.name),
      overview: const OverviewModel(),
      parentId: null,
      playlistId: null,
      images: logo.isEmpty ? null : ImagesData(logo: ImageData(path: logo, key: logo)),
      childCount: null,
      primaryRatio: null,
      userData: const UserData(),
      canDownload: false,
      canDelete: false,
      jellyType: null,
    );

    final model = LiveTvPlaybackModel(
      channel: channel,
      item: item,
      media: Media(url: channel.streamUrl!, headers: headers),
    );

    if (state.isNativePlayerActive) {
      await state.updateTVGuide(liveTvNativeList(ref.read(liveTvListedProvider())));
    }
    return loadPlaybackItem(model, Duration.zero);
  }

  /// Used by SyncPlay when the group ends, stops or removes us, so no dead player screen is left behind.
  Future<void> stopAndClosePlayer({bool closeRoute = true}) async {
    _playGeneration++;
    ref.read(liveTvOpeningProvider.notifier).cancel();
    ref.read(isVideoPlayerRouteOpenProvider.notifier).state = false;
    _bufferingDebouncer?.reset();
    // stop() reads the model synchronously before its first await; its delayed report must not block us.
    unawaited(state.stop());
    ref.read(playBackModel.notifier).update((_) => null);
    if (closeRoute) {
      state.closePlayerRoute();
    }
  }

  Future<bool> takeScreenshot() async {
    final syncPath = ref.read(clientSettingsProvider).syncPath;
    // Early return here if we don't have a set/valid path. Skips actually taking the screenshot
    // which would be discarded.
    if (syncPath == null) {
      return false;
    }

    final screenshotsPath = p.join(syncPath, "Screenshots");
    final screenshotBuf = await state.takeScreenshot();

    if (screenshotBuf != null) {
      final savePathDirectory = Directory(screenshotsPath);

      // Should we try to create the directory instead?
      if (!await savePathDirectory.exists()) {
        return false;
      }

      final fileExtension = "png";
      final paddingAmount = 3;

      int maxNumber = 0;

      await for (var file in savePathDirectory.list()) {
        final finalSegment = file.uri.pathSegments.last;

        if (file is File && p.extension(finalSegment) == ".$fileExtension") {
          final match = RegExp(r'(\d+)').firstMatch(finalSegment);

          if (match != null) {
            final fileNumber = int.parse(match.group(0)!);

            if (fileNumber > maxNumber) {
              maxNumber = fileNumber;
            }
          }
        }
      }

      maxNumber += 1;

      final maxNumberStr = maxNumber.toString().padLeft(paddingAmount, '0');
      final screenshotName = '$maxNumberStr.$fileExtension';
      final screenshotPath = p.join(screenshotsPath, screenshotName);

      final screenshotFile = File(screenshotPath);
      await screenshotFile.writeAsBytes(screenshotBuf);

      return true;
    }

    return false;
  }

  // User-initiated actions (go through SyncPlay if active)

  Future<void> userPlay() async {
    if (_isSyncPlayActive) {
      // Request only: the server answers with a scheduled Unpause for the whole group.
      await ref.read(syncPlayProvider.notifier).requestUnpause();
    } else {
      await state.play();
    }
  }

  /// Pauses locally at once for responsiveness; the Pause command that follows aligns everyone.
  Future<void> userPause() async {
    if (_isSyncPlayActive) {
      _playGeneration++;
      _syncPlayAction = true;
      try {
        await state.pause();
      } finally {
        _syncPlayAction = false;
      }
      await ref.read(syncPlayProvider.notifier).requestPause();
    } else {
      await state.pause();
    }
  }

  /// In a group the seek is applied locally so the slider does not snap back, but the player stays paused:
  /// the server's Seek and the following Unpause resume playback (resuming here gave play-pause-play).
  Future<void> userSeek(Duration position) async {
    final wasPlaying = playbackState.playing;
    if (_isSyncPlayActive) {
      _playGeneration++;
      _syncPlayAction = true;
      try {
        await state.pause();
        await state.seek(position);
      } finally {
        _syncPlayAction = false;
      }
      final positionTicks = secondsToTicks(position.inMilliseconds / 1000);
      await ref.read(syncPlayProvider.notifier).requestSeek(positionTicks);
    } else {
      await state.seek(position);
      if (wasPlaying && !playbackState.playing) {
        await state.play();
      }
    }
  }

  /// In a group this halts group playback on this device (`SetIgnoreWait`); the caller pops the route.
  /// Local flags flip and the player stops before the request, so a slow server never keeps audio playing.
  Future<void> userStop() async {
    Future<void>? halt;
    if (_isSyncPlayActive) {
      halt = ref.read(syncPlayProvider.notifier).haltPlayback(stopLocalPlayer: false);
    }
    await stopAndClosePlayer(closeRoute: false);
    await halt;
  }

  Future<void> userPlayOrPause() async {
    if (playbackState.playing) {
      await userPause();
    } else {
      await userPlay();
    }
  }
}
