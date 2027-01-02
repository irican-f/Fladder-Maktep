import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:async/async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:volume_controller/volume_controller.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/chapters_model.dart';
import 'package:fladder/models/items/media_segments_model.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/media_playback_model.dart';
import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/pip_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/settings/video_player_settings_provider.dart';
import 'package:fladder/providers/syncplay/syncplay_provider.dart';
import 'package:fladder/providers/track_preferences_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/screens/shared/default_title_bar.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/media/components/item_logo.dart';
import 'package:fladder/screens/video_player/components/live_tv_channel_browser.dart';
import 'package:fladder/screens/video_player/components/syncplay_command_indicator.dart';
import 'package:fladder/screens/video_player/components/video_playback_information.dart';
import 'package:fladder/screens/video_player/components/video_player_brightness_indicator.dart';
import 'package:fladder/screens/video_player/components/video_player_controls_extras.dart';
import 'package:fladder/screens/video_player/components/video_player_options_sheet.dart';
import 'package:fladder/screens/video_player/components/video_player_quality_controls.dart';
import 'package:fladder/screens/video_player/components/video_player_screenshot_indicator.dart';
import 'package:fladder/screens/video_player/components/video_player_seek_indicator.dart';
import 'package:fladder/screens/video_player/components/video_player_speed_indicator.dart';
import 'package:fladder/screens/video_player/components/video_player_subtitle_offset_indicator.dart';
import 'package:fladder/screens/video_player/components/video_player_track_chips.dart';
import 'package:fladder/screens/video_player/components/video_player_volume_indicator.dart';
import 'package:fladder/screens/video_player/components/video_progress_bar.dart';
import 'package:fladder/screens/video_player/components/video_volume_slider.dart';
import 'package:fladder/util/tv_platform.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/duration_extensions.dart';
import 'package:fladder/util/input_handler.dart';
import 'package:fladder/util/list_padding.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/full_screen_helpers/full_screen_wrapper.dart';
import 'package:fladder/widgets/shared/back_intent_dpad.dart';
import 'package:fladder/widgets/syncplay/syncplay_badge.dart';
import 'package:fladder/wrappers/pip_manager.dart';

class DesktopControls extends ConsumerStatefulWidget {
  final bool nextUpVisible;

  const DesktopControls({this.nextUpVisible = false, super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _DesktopControlsState();
}

class _DesktopControlsState extends ConsumerState<DesktopControls> {
  final GlobalKey _bottomControlsKey = GlobalKey();

  late final initInputDevice = AdaptiveLayout.inputDeviceOf(context);

  late RestartableTimer timer = RestartableTimer(
    const Duration(seconds: 5),
    () => mounted ? toggleOverlay(value: false) : null,
  );

  double? previousVolume;

  final fadeDuration = const Duration(milliseconds: 350);
  bool showOverlay = true;
  bool wasPlaying = false;
  SystemUiMode? _currentSystemUiMode;

  bool _speedBoostActive = false;
  double? _originalSpeed;

  Offset? _doubleTapPosition;

  final SeekIndicatorController _seekController = SeekIndicatorController();

  late final double topPadding = MediaQuery.of(context).viewPadding.top;
  late final double bottomPadding = MediaQuery.of(context).viewPadding.bottom;

  EdgeInsets _stablePadding = EdgeInsets.zero;
  Orientation? _stablePaddingOrientation;

  String? _vDragSide;
  double? _vDragStartValue;
  double? _vDragLastValue;

  int? _lastSelectedSubtitleIndex;

  /// D-pad: the play/pause button takes focus whenever the controls are revealed.
  final FocusNode _playPauseFocus = FocusNode();

  /// Groups the controls so a key handler can tell whether focus is inside them.
  final FocusNode _overlayFocus = FocusNode(canRequestFocus: false, skipTraversal: true);

  @override
  void initState() {
    super.initState();
    timer.reset();
    _lastSelectedSubtitleIndex = null;
    _focusPlayPauseOnDpad();
    FocusManager.instance.addListener(_keepFocusInPlayer);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    timer.cancel();
    FocusManager.instance.removeListener(_keepFocusInPlayer);
    _deactivateSpeedBoost();
    _playPauseFocus.dispose();
    _overlayFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isInPip = ref.watch(pipStateProvider).asData?.value ?? false;
    final player = ref.watch(videoPlayerProvider);
    if (isInPip) {
      // Keep only the subtitle widget so it's captured in the PiP frame.
      final pipSubtitleWidget = player.subtitleWidget(false, controlsKey: _bottomControlsKey);
      return Stack(children: [if (pipSubtitleWidget != null) Positioned.fill(child: pipSubtitleWidget)]);
    }
    final mediaSegments = ref.watch(playBackModel.select((value) => value?.mediaSegments));
    final subtitleWidget = player.subtitleWidget(showOverlay && !widget.nextUpVisible, controlsKey: _bottomControlsKey);
    final isDesktop = AdaptiveLayout.of(context).isDesktop || kIsWeb;
    final speedBoostEnabled = ref.watch(videoPlayerSettingsProvider.select((value) => value.enableSpeedBoost));

    return MediaQuery(
      data: _stableMediaQuery(context),
      child: Listener(
        onPointerSignal: setVolume,
        // With the arrows in use, the [MouseRegion] below hears nothing: a click on the hidden bar paused the video.
        onPointerHover: AdaptiveLayout.of(context).isDesktop || kIsWeb
            ? (event) => event.kind == PointerDeviceKind.mouse ? toggleOverlay(value: true) : null
            : null,
        child: InputHandler(
          autoFocus: true,
          keyMap: ref.watch(videoPlayerSettingsProvider.select((value) => value.currentShortcuts)),
          keyMapResult: _onKey,
          onKeyEvent: (node, event) {
            if (isDesktop && speedBoostEnabled && event.logicalKey == LogicalKeyboardKey.space) {
              return _handleSpacebarEvent(event);
            }
            final media = _handleMediaKey(event);
            if (media != KeyEventResult.ignored) {
              return media;
            }
            return _handleDpadKey(event);
          },
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop) {
                closePlayer();
              }
            },
            child: MouseRegion(
              cursor: showOverlay ? SystemMouseCursors.basic : SystemMouseCursors.none,
              // Hover only means something for a mouse: on web a touch also enters and exits
              // this region, and the exit on finger-up hid the controls right after each tap.
              onExit: (event) => event.kind == PointerDeviceKind.mouse ? toggleOverlay(value: false) : null,
              onEnter: (event) => event.kind == PointerDeviceKind.mouse ? toggleOverlay(value: true) : null,
              onHover: AdaptiveLayout.of(context).isDesktop || kIsWeb
                  ? (event) => event.kind == PointerDeviceKind.mouse ? toggleOverlay(value: true) : null
                  : null,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: widget.nextUpVisible,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 250),
                        opacity: widget.nextUpVisible ? 0 : 1,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: SafeArea(
                                top: true,
                                bottom: false,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: initInputDevice == InputDevice.pointer
                                      ? () => ref.read(videoPlayerProvider.notifier).userPlayOrPause()
                                      : () => toggleOverlay(),
                                  onDoubleTapDown: initInputDevice == InputDevice.touch ? _handleDoubleTapDown : null,
                                  onDoubleTap: initInputDevice == InputDevice.pointer
                                      ? () => fullScreenHelper.toggleFullScreen(ref)
                                      : _handleDoubleTapSeek,
                                  onLongPressStart: initInputDevice == InputDevice.touch ? _handleLongPressStart : null,
                                  onLongPressEnd: initInputDevice == InputDevice.touch ? _handleLongPressEnd : null,
                                  onVerticalDragStart: initInputDevice == InputDevice.touch
                                      ? _handleVerticalDragStart
                                      : null,
                                  onVerticalDragUpdate: initInputDevice == InputDevice.touch
                                      ? _handleVerticalDragUpdate
                                      : null,
                                  onVerticalDragEnd: initInputDevice == InputDevice.touch
                                      ? _handleVerticalDragEnd
                                      : null,
                                  // Do NOT add a pointer play/pause handler on pointer-down here
                                  // (upstream #986 used onHorizontalDragDown). Flutter invokes the
                                  // drag recognizer's onDown immediately on pointer-down, before the
                                  // gesture arena resolves, so a plain click toggled twice: once on
                                  // press and again via onTap on release — pausing and instantly
                                  // resuming. Toggling lives on onTap above, which also routes through
                                  // userPlayOrPause so a pause propagates to the SyncPlay group;
                                  // player.playOrPause() bypasses SyncPlay entirely.
                                ),
                              ),
                            ),
                            Consumer(
                              builder: (context, ref, child) {
                                final playing = ref.watch(mediaPlaybackProvider.select((value) => value.playing));
                                final buffering = ref.watch(mediaPlaybackProvider.select((value) => value.buffering));
                                final errorPlaying = ref.watch(
                                  mediaPlaybackProvider.select((value) => value.errorPlaying),
                                );
                                // Buffering shows on every device, even with the controls hidden; the error card replaces it.
                                if (buffering && !errorPlaying) {
                                  return const IgnorePointer(child: Center(child: CircularProgressIndicator()));
                                }
                                if (!AdaptiveLayout.of(context).isDesktop) {
                                  return const SizedBox.shrink();
                                }
                                return playButton(playing, buffering);
                              },
                            ),
                            // Hidden controls can't hold D-pad focus, so the next key reaches _handleDpadKey and
                            // reveals them instead of pressing an invisible button.
                            ExcludeFocus(
                              excluding:
                                  !showOverlay && ref.watch(argumentsStateProvider.select((value) => value.htpcMode)),
                              child: Focus(
                                focusNode: _overlayFocus,
                                child: IgnorePointer(
                                  ignoring: !showOverlay,
                                  child: AnimatedOpacity(
                                    duration: fadeDuration,
                                    opacity: showOverlay ? 1 : 0,
                                    child: GestureDetector(
                                      onTap: initInputDevice == InputDevice.pointer ? null : () => toggleOverlay(),
                                      child: Column(
                                        children: [topButtons(context), const Spacer(), bottomButtons(context)],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            VideoPlayerSeekIndicator(controller: _seekController),
                            const VideoPlayerVolumeIndicator(),
                            const VideoPlayerSubtitleOffsetIndicator(),
                            const VideoPlayerBrightnessIndicator(),
                            const VideoPlayerSpeedIndicator(),
                            const VideoPlayerScreenshotIndicator(),
                            const SyncPlayCommandIndicator(),
                            Consumer(
                              builder: (context, ref, child) {
                                final position = ref.watch(mediaPlaybackProvider.select((value) => value.position));
                                final skippedSegments = ref.watch(
                                  mediaPlaybackProvider.select((value) => value.skippedSegments),
                                );
                                MediaSegment? segment = mediaSegments?.atPosition(position);
                                SegmentVisibility forceShow =
                                    segment?.visibility(position, force: showOverlay) ?? SegmentVisibility.hidden;
                                final segmentSkipType = ref.watch(
                                  videoPlayerSettingsProvider.select(
                                    (value) => value.segmentSkipSettings[segment?.type],
                                  ),
                                );

                                final segmentId = segment != null
                                    ? '${segment.type.name}_${segment.start.inMilliseconds}'
                                    : null;
                                final wasSkipped = segmentId != null && skippedSegments.contains(segmentId);

                                final autoSkip =
                                    forceShow != SegmentVisibility.hidden &&
                                    (segmentSkipType == SegmentSkip.skip ||
                                        (segmentSkipType == SegmentSkip.skipOnce && !wasSkipped)) &&
                                    player.lastState?.buffering == false;

                                if (autoSkip) {
                                  skipToSegmentEnd(segment, segmentId);
                                }
                                return Stack(
                                  children: [
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Padding(
                                        padding: const EdgeInsets.all(32),
                                        child: SkipSegmentButton(
                                          segment: segment,
                                          skipType: segmentSkipType,
                                          visibility: forceShow,
                                          pressedSkip: () => skipToSegmentEnd(segment, null),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Keep the existing subtitle widget visible while Next-up hides the controls.
                  if (subtitleWidget != null) Positioned.fill(child: subtitleWidget),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  MediaQueryData _stableMediaQuery(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final current = mediaQuery.viewPadding;
    if (_stablePaddingOrientation != mediaQuery.orientation) {
      _stablePaddingOrientation = mediaQuery.orientation;
      _stablePadding = current;
    } else {
      _stablePadding = EdgeInsets.fromLTRB(
        math.max(_stablePadding.left, current.left),
        math.max(_stablePadding.top, current.top),
        math.max(_stablePadding.right, current.right),
        math.max(_stablePadding.bottom, current.bottom),
      );
    }
    return mediaQuery.copyWith(padding: _stablePadding, viewPadding: _stablePadding);
  }

  Widget playButton(bool playing, bool buffering) {
    return Align(
      alignment: Alignment.center,
      child: AnimatedScale(
        curve: Curves.easeInOutCubicEmphasized,
        scale: playing
            ? 0
            : buffering
            ? 0
            : 1,
        duration: const Duration(milliseconds: 250),
        child: IconButton.outlined(
          onPressed: () => ref.read(videoPlayerProvider.notifier).userPlay(),
          isSelected: true,
          iconSize: 65,
          tooltip: context.localized.playerPlay,
          icon: const Icon(IconsaxPlusBold.play),
        ),
      ),
    );
  }

  Widget topButtons(BuildContext context) {
    final currentItem = ref.watch(playBackModel.select((value) => value?.item));
    final maxHeight = 150.clamp(50, (MediaQuery.sizeOf(context).height * 0.25).clamp(51, double.maxFinite)).toDouble();
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black.withValues(alpha: 0.8), Colors.black.withValues(alpha: 0)],
        ),
      ),
      child: Padding(
        padding: MediaQuery.paddingOf(context).copyWith(bottom: 0, top: 0),
        child: Container(
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              const Align(alignment: Alignment.topCenter, child: DefaultTitleBar()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  spacing: 16,
                  mainAxisSize: MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: context.localized.playerMinimize,
                      onPressed: () => minimizePlayer(context),
                      icon: const Icon(IconsaxPlusLinear.arrow_down_1, size: 24),
                    ),
                    if (currentItem != null)
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: maxHeight),
                                child: ItemLogo(
                                  item: currentItem,
                                  imageAlignment: Alignment.topLeft,
                                  textStyle: Theme.of(context).textTheme.headlineLarge,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SyncPlayBadge(),
                    StopPlaybackButton(onPressed: closePlayer),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget bottomButtons(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final playing = ref.watch(mediaPlaybackProvider.select((state) => state.playing));
        final bitRateOptions = ref.watch(playBackModel.select((value) => value?.bitRateOptions));
        final isLiveStream = ref.watch(playBackModel.select((value) => value?.isLiveStream == true));
        final isPhone = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone;
        return Container(
          key: _bottomControlsKey,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Colors.black.withValues(alpha: 0.8), Colors.black.withValues(alpha: 0)],
            ),
          ),
          child: Padding(
            padding: MediaQuery.paddingOf(
              context,
            ).add(EdgeInsets.symmetric(horizontal: isPhone ? 8 : 16).copyWith(bottom: 12)),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: isPhone ? 8 : 12),
                  child: Consumer(
                    builder: (context, ref, child) {
                      // When the controls overlay is hidden, do not subscribe to 1Hz position updates.
                      final mediaPlayback = showOverlay
                          ? ref.watch(mediaPlaybackProvider)
                          : ref.read(mediaPlaybackProvider);
                      return progressBar(mediaPlayback);
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      flex: 2,
                      child: Row(
                        children: <Widget>[
                          IconButton(
                            tooltip: context.localized.moreOptions,
                            onPressed: () => showVideoPlayerOptions(context, () => minimizePlayer(context)),
                            icon: const Icon(IconsaxPlusLinear.more),
                          ),
                          if (pipPlatformSupported && MediaQuery.orientationOf(context) == Orientation.landscape)
                            IconButton(
                              tooltip: context.localized.pictureInPictureTitle,
                              onPressed: () async {
                                final ok = await ref.read(pipManagerProvider).enter();
                                if (!ok && context.mounted) {
                                  FladderSnack.show(context.localized.pictureInPictureNotSupported, context: context);
                                }
                              },
                              icon: const Icon(IconsaxPlusLinear.screenmirroring),
                            ),
                          if (AdaptiveLayout.layoutOf(context) >= ViewSize.desktop ||
                              AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad)
                            Flexible(child: VideoPlayerTrackChips(onOpened: resetTimer))
                          else if (AdaptiveLayout.layoutOf(context) == ViewSize.tablet) ...[
                            IconButton(
                              tooltip: context.localized.subtitles,
                              onPressed: () => showSubSelection(context),
                              icon: const Icon(IconsaxPlusLinear.subtitle),
                            ),
                            IconButton(
                              tooltip: context.localized.audio(1),
                              onPressed: () => showAudioSelection(context),
                              icon: const Icon(IconsaxPlusLinear.audio_square),
                            ),
                          ],
                        ].addInBetween(const SizedBox(width: 4)),
                      ),
                    ),
                    previousButton,
                    previousChapterButton(ref),
                    if (!isLiveStream) seekBackwardButton(ref),
                    IconButton.filledTonal(
                      focusNode: _playPauseFocus,
                      iconSize: isPhone ? 32 : 38,
                      tooltip: playing ? context.localized.playerPause : context.localized.playerPlay,
                      onPressed: () {
                        ref.read(videoPlayerProvider.notifier).userPlayOrPause();
                      },
                      icon: Icon(playing ? IconsaxPlusBold.pause : IconsaxPlusBold.play),
                    ),
                    if (!isLiveStream) seekForwardButton(ref),
                    nextChapterButton(ref),
                    nextVideoButton,
                    Flexible(
                      flex: 2,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Spacer(),
                          if (isLiveStream)
                            IconButton(
                              tooltip: context.localized.channelBrowser,
                              onPressed: () => showLiveTvChannelBrowser(context),
                              icon: const Icon(IconsaxPlusLinear.grid_2),
                            ),
                          if (AdaptiveLayout.viewSizeOf(context) >= ViewSize.tablet &&
                              ref.read(videoPlayerProvider).hasPlayer) ...{
                            if (bitRateOptions?.isNotEmpty == true)
                              Tooltip(
                                message: context.localized.qualityOptionsTitle,
                                child: IconButton(
                                  onPressed: () => openQualityOptions(context),
                                  icon: const Icon(IconsaxPlusLinear.speedometer),
                                ),
                              ),
                          },
                          if ((initInputDevice == InputDevice.pointer || AdaptiveLayout.of(context).isDesktop) &&
                              AdaptiveLayout.viewSizeOf(context) > ViewSize.phone) ...[
                            VideoVolumeSlider(onChanged: () => resetTimer()),
                            const FullScreenButton(),
                          ] else if (kIsWeb)
                            // Mobile web: the browser chrome takes screen space, so keep fullscreen reachable.
                            const FullScreenButton(),
                        ].addInBetween(const SizedBox(width: 8)),
                      ),
                    ),
                  ].addInBetween(SizedBox(width: isPhone ? 2 : 6)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget progressBar(MediaPlaybackModel mediaPlayback) {
    return Consumer(
      builder: (context, ref, child) {
        final playbackModel = ref.watch(playBackModel);
        final item = playbackModel?.item;
        final isLiveStream = playbackModel?.isLiveStream == true;
        // "Transcodage", "SDR HD": jargon for most users, shown only with the technical info setting.
        final showTechnicalInfo = ref.watch(videoPlayerSettingsProvider.select((value) => value.showTechnicalInfo));

        // Live streams (e.g. Jellybot live TV): no progress bar, no time, no endsAt.
        if (isLiveStream) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (AdaptiveLayout.of(context).isDesktop) item?.label(context.localized),
                        context.localized.liveTv,
                      ].nonNulls.join(' - '),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 2,
                    ),
                  ),
                  const Spacer(),
                  if (playbackModel != null && showTechnicalInfo)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => showVideoPlaybackInformation(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Text(playbackModel.label(context) ?? ""),
                        ),
                      ),
                    ),
                  if (item?.streamModel?.mediaInfoTag != null && showTechnicalInfo)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(item?.streamModel?.mediaInfoTag ?? ""),
                      ),
                    ),
                ].addPadding(const EdgeInsets.symmetric(horizontal: 4)),
              ),
            ],
          );
        }

        final List<String?> details = [
          if (AdaptiveLayout.of(context).isDesktop) item?.label(context.localized),
          () {
            final remainingMs =
                (mediaPlayback.duration.inMilliseconds - mediaPlayback.position.inMilliseconds) ~/
                ref.read(playbackRateProvider);
            if (remainingMs <= 0) return null;
            const maxRemainingMs = 8640000000000000;
            if (remainingMs > maxRemainingMs) return null;
            try {
              return context.localized.endsAt(DateTime.now().add(Duration(milliseconds: remainingMs)));
            } catch (_) {
              return null;
            }
          }(),
        ];
        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    details.nonNulls.join(' - '),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    maxLines: 2,
                  ),
                ),
                const Spacer(),
                if (playbackModel != null && showTechnicalInfo)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => showVideoPlaybackInformation(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(playbackModel.label(context) ?? ""),
                      ),
                    ),
                  ),
                if (item != null && showTechnicalInfo) ...{
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Text(item.streamModel?.mediaInfoTag ?? ""),
                    ),
                  ),
                },
              ].addPadding(const EdgeInsets.symmetric(horizontal: 4)),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 25,
              child: VideoProgressBar(
                wasPlayingChanged: (value) => wasPlaying = value,
                wasPlaying: wasPlaying,
                duration: mediaPlayback.duration,
                position: mediaPlayback.position,
                buffer: mediaPlayback.buffer,
                buffering: mediaPlayback.buffering,
                timerReset: () => timer.reset(),
                onPositionChanged: (position) => ref.read(videoPlayerProvider.notifier).userSeek(position),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(mediaPlayback.position.readAbleDuration, style: Theme.of(context).textTheme.bodyMedium),
                Text(
                  "-${(mediaPlayback.duration - mediaPlayback.position).readAbleDuration}",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget get previousButton {
    return Consumer(
      builder: (context, ref, child) {
        final previousVideo = ref.watch(playBackModel.select((value) => value?.previousVideo));
        return Tooltip(
          message: previousVideo?.detailedName(context.localized) ?? context.localized.previousVideo,
          textAlign: TextAlign.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.95),
          ),
          textStyle: Theme.of(context).textTheme.labelLarge,
          child: IconButton(
            onPressed: loadPreviousVideo(ref, video: previousVideo),
            iconSize: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone ? 24 : 30,
            icon: const Icon(IconsaxPlusLinear.backward),
          ),
        );
      },
    );
  }

  Function()? loadPreviousVideo(WidgetRef ref, {ItemBaseModel? video}) {
    final previousVideo = video ?? ref.read(playBackModel.select((value) => value?.previousVideo));
    final buffering = ref.read(mediaPlaybackProvider.select((value) => value.buffering));
    return previousVideo != null && !buffering ? () => ref.read(playbackModelHelper).loadNewVideo(previousVideo) : null;
  }

  Widget get nextVideoButton {
    return Consumer(
      builder: (context, ref, child) {
        final nextVideo = ref.watch(playBackModel.select((value) => value?.nextVideo));
        return Tooltip(
          message: nextVideo?.detailedName(context.localized) ?? context.localized.nextVideo,
          textAlign: TextAlign.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.95),
          ),
          textStyle: Theme.of(context).textTheme.labelLarge,
          child: IconButton(
            onPressed: loadNextVideo(ref, video: nextVideo),
            iconSize: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone ? 24 : 30,
            icon: const Icon(IconsaxPlusLinear.forward),
          ),
        );
      },
    );
  }

  Function()? loadNextVideo(WidgetRef ref, {ItemBaseModel? video}) {
    final nextVideo = video ?? ref.read(playBackModel.select((value) => value?.nextVideo));
    final buffering = ref.read(mediaPlaybackProvider.select((value) => value.buffering));
    return nextVideo != null && !buffering ? () => ref.read(playbackModelHelper).loadNewVideo(nextVideo) : null;
  }

  Widget seekBackwardButton(WidgetRef ref) {
    final backwardSpeed = ref.read(
      userProvider.select((value) => value?.userSettings?.skipBackDuration.inSeconds ?? 30),
    );
    return IconButton(
      onPressed: () => seekBack(ref, seconds: backwardSpeed),
      tooltip: context.localized.playerSeekBack(backwardSpeed),
      iconSize: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone ? 32 : 40,
      icon: Stack(
        alignment: Alignment.center,
        children: [
          Icon(IconsaxPlusBroken.refresh, size: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone ? 36 : 45),
          Transform.translate(
            offset: const Offset(0, 1),
            child: Text("-$backwardSpeed", style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget seekForwardButton(WidgetRef ref) {
    final forwardSpeed = ref.read(
      userProvider.select((value) => value?.userSettings?.skipForwardDuration.inSeconds ?? 30),
    );
    return IconButton(
      onPressed: () => seekForward(ref, seconds: forwardSpeed),
      tooltip: context.localized.playerSeekForward(forwardSpeed),
      iconSize: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone ? 32 : 40,
      icon: Stack(
        alignment: Alignment.center,
        children: [
          Transform.flip(
            flipX: true,
            child: Icon(
              IconsaxPlusBroken.refresh,
              size: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone ? 36 : 45,
            ),
          ),
          Transform.translate(
            offset: const Offset(0, 1),
            child: Text(forwardSpeed.toString(), style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget nextChapterButton(WidgetRef ref) {
    if (AdaptiveLayout.viewSizeOf(context) < ViewSize.tablet) {
      return const SizedBox.shrink();
    }
    return Consumer(
      builder: (context, ref2, child) {
        final chapters = ref.read(playBackModel.select((value) => value?.chapters)) ?? [];
        final position = ref.read(mediaPlaybackProvider).position;
        final enabled = chapters.nextChapter(position) != null;
        return IconButton(
          onPressed: enabled ? () => _nextChapter(ref) : null,
          iconSize: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone ? 24 : 30,
          tooltip: context.localized.nextChapter,
          icon: const Icon(IconsaxPlusLinear.arrow_right_1),
        );
      },
    );
  }

  Widget previousChapterButton(WidgetRef ref) {
    if (AdaptiveLayout.viewSizeOf(context) < ViewSize.tablet) {
      return const SizedBox.shrink();
    }
    return Consumer(
      builder: (context, ref2, child) {
        final chapters = ref.read(playBackModel.select((value) => value?.chapters));
        final enabled = chapters?.isNotEmpty == true;
        return IconButton(
          onPressed: enabled ? () => _previousChapter(ref) : null,
          iconSize: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone ? 24 : 30,
          tooltip: context.localized.prevChapter,
          icon: const Icon(IconsaxPlusLinear.arrow_left_3),
        );
      },
    );
  }

  void _previousChapter(WidgetRef ref) {
    final chapters = ref.read(playBackModel.select((value) => value?.chapters)) ?? [];
    final position = ref.read(mediaPlaybackProvider).position;
    final target = chapters.previousChapter(position);
    if (target == null) return;
    ref.read(videoPlayerProvider).seek(target.startPosition);
    resetTimer();
  }

  void _nextChapter(WidgetRef ref) {
    final chapters = ref.read(playBackModel.select((value) => value?.chapters)) ?? [];
    final position = ref.read(mediaPlaybackProvider).position;
    final next = chapters.nextChapter(position);
    if (next == null) return;
    ref.read(videoPlayerProvider).seek(next.startPosition);
    resetTimer();
  }

  void skipToSegmentEnd(MediaSegment? mediaSegment, String? segmentId) {
    final end = mediaSegment?.end;
    if (end != null) {
      resetTimer();
      ref.read(videoPlayerProvider.notifier).userSeek(end);

      if (segmentId != null) {
        Future(() {
          final currentSkipped = ref.read(mediaPlaybackProvider).skippedSegments;
          ref
              .read(mediaPlaybackProvider.notifier)
              .update((state) => state.copyWith(skippedSegments: {...currentSkipped, segmentId}));
        });
      }
    }
  }

  void seekBack(WidgetRef ref, {int seconds = 15}) {
    _seek(ref, -seconds);
  }

  void seekForward(WidgetRef ref, {int seconds = 15}) {
    _seek(ref, seconds);
  }

  void _seek(WidgetRef ref, int seconds) {
    final mediaPlayback = ref.read(mediaPlaybackProvider);
    resetTimer();
    final newPosition = (mediaPlayback.position.inSeconds + seconds).clamp(0, mediaPlayback.duration.inSeconds);
    ref.read(videoPlayerProvider.notifier).userSeek(Duration(seconds: newPosition));
  }

  void stepBack(WidgetRef ref) {
    _step(ref, -1);
  }

  void stepForward(WidgetRef ref) {
    _step(ref, 1);
  }

  void _step(WidgetRef ref, int frames) {
    final mediaPlayback = ref.read(mediaPlaybackProvider);
    final framerate = ref.read(playBackModel.select((value) => value?.mediaStreams?.videoStreams.first.frameRate));
    if (framerate == null || framerate == 0) return;

    final step = ((1000000.0 / framerate) * frames).round();
    resetTimer();
    final newPosition = (mediaPlayback.position.inMicroseconds + step).clamp(0, mediaPlayback.duration.inMicroseconds);
    ref.read(videoPlayerProvider).seek(Duration(microseconds: newPosition));
  }

  void seekBackWithIndicator() {
    _seekController.seekBack();
  }

  void seekForwardWithIndicator() {
    _seekController.seekForward();
  }

  void toggleOverlay({bool? value}) {
    if (showOverlay == (value ?? !showOverlay)) return;
    setState(() => showOverlay = (value ?? !showOverlay));
    resetTimer();

    final desiredMode = showOverlay ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky;

    if (_currentSystemUiMode != desiredMode) {
      _currentSystemUiMode = desiredMode;
      SystemChrome.setEnabledSystemUIMode(desiredMode, overlays: []);
    }

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );
  }

  void minimizePlayer(BuildContext context) {
    clearOverlaySettings();
    ref.read(isVideoPlayerRouteOpenProvider.notifier).state = false;
    ref.read(mediaPlaybackProvider.notifier).update((state) => state.copyWith(state: VideoPlayerState.minimized));
    Navigator.of(context).pop();
  }

  void resetTimer() => timer.reset();

  Future<void> closePlayer() async {
    clearOverlaySettings();
    // Mark the route closed now so a SyncPlay _startPlayback arriving during the pop knows to push a new one.
    ref.read(isVideoPlayerRouteOpenProvider.notifier).state = false;
    // Fire-and-forget: userStop() halts group playback first (SetIgnoreWait) and then stops the wrapper,
    // whose ~1-2 s session report would reach `ref` after the route pop disposed the widget.
    unawaited(ref.read(videoPlayerProvider.notifier).userStop());
    await WidgetsBinding.instance.endOfFrame;
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> clearOverlaySettings() async {
    toggleOverlay(value: true);
    if (initInputDevice != InputDevice.pointer) {
      ScreenBrightness().resetApplicationScreenBrightness();
    } else {
      disableFullScreen();
    }

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarIconBrightness: ref.read(clientSettingsProvider.select((value) => value.statusBarBrightness(context))),
      ),
    );

    timer.cancel();
  }

  Future<void> disableFullScreen() async {
    resetTimer();
    if (AdaptiveLayout.of(context).isDesktop && defaultTargetPlatform != TargetPlatform.macOS) {
      fullScreenHelper.closeFullScreen(ref);
    }
  }

  void setVolume(PointerEvent event) {
    if (event is PointerScrollEvent) {
      if (event.scrollDelta.dy > 0) {
        ref.read(videoPlayerSettingsProvider.notifier).steppedVolume(-5);
      } else {
        ref.read(videoPlayerSettingsProvider.notifier).steppedVolume(5);
      }
    }
  }

  void _activateSpeedBoost() {
    if (_speedBoostActive) return;
    // The rate belongs to SyncPlay's drift correction in a group; a local boost would desynchronise us.
    if (ref.read(isSyncPlayActiveProvider)) {
      return;
    }

    final settings = ref.read(videoPlayerSettingsProvider);
    if (!settings.enableSpeedBoost || !ref.read(videoPlayerProvider).supportsFractionalSpeed) return;

    _originalSpeed = ref.read(playbackRateProvider);
    _speedBoostActive = true;
    ref.read(videoPlayerProvider).setSpeed(settings.speedBoostRate);
    ref.read(playbackRateProvider.notifier).state = settings.speedBoostRate;
  }

  void _deactivateSpeedBoost() {
    if (!_speedBoostActive) return;

    _speedBoostActive = false;
    if (_originalSpeed != null) {
      ref.read(videoPlayerProvider).setSpeed(_originalSpeed!);
      ref.read(playbackRateProvider.notifier).state = _originalSpeed!;
      _originalSpeed = null;
    }
  }

  // --- Keyboard Speed Boost Handler (Desktop) ---

  KeyEventResult _handleSpacebarEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      return KeyEventResult.handled;
    } else if (event is KeyRepeatEvent) {
      final isPlaying = ref.read(mediaPlaybackProvider.select((value) => value.playing));
      if (isPlaying) {
        _activateSpeedBoost();
      }
      return KeyEventResult.handled;
    } else if (event is KeyUpEvent) {
      if (_speedBoostActive) {
        _deactivateSpeedBoost();
      } else {
        ref.read(videoPlayerProvider.notifier).userPlayOrPause();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Media keys of a TV web build's remote (delivered as `LogicalKeyboardKey.media*`), on top of the
  /// user-configurable hotkeys. Only there: elsewhere the system media session (SMTC, Android's media session)
  /// already handles them, and handling them here too would toggle twice.
  KeyEventResult _handleMediaKey(KeyEvent event) {
    if (tvPlatform == TvPlatform.none) {
      return KeyEventResult.ignored;
    }
    final hotKey = switch (event.logicalKey) {
      LogicalKeyboardKey.mediaPlayPause => VideoHotKeys.playPause,
      LogicalKeyboardKey.mediaStop => VideoHotKeys.exit,
      LogicalKeyboardKey.mediaFastForward => VideoHotKeys.seekForwardInstant,
      LogicalKeyboardKey.mediaRewind => VideoHotKeys.seekBackInstant,
      _ => null,
    };
    final play = event.logicalKey == LogicalKeyboardKey.mediaPlay;
    if (hotKey == null && !play && event.logicalKey != LogicalKeyboardKey.mediaPause) {
      return KeyEventResult.ignored;
    }
    if (event is KeyUpEvent) {
      return KeyEventResult.handled;
    }
    if (_isTvRemote) {
      toggleOverlay(value: true);
    }
    if (hotKey != null) {
      return _onKey(hotKey) ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    final notifier = ref.read(videoPlayerProvider.notifier);
    play ? notifier.userPlay() : notifier.userPause();
    return KeyEventResult.handled;
  }

  /// TV and desktop `--htpc`: a remote drives the player. Not the transient [InputDevice.dPad], which any arrow on a
  /// desktop keyboard switches to and which must keep its seek/volume arrows there.
  bool get _isTvRemote => ref.read(argumentsStateProvider).htpcMode;

  static final _dpadDirections = {
    LogicalKeyboardKey.arrowUp: TraversalDirection.up,
    LogicalKeyboardKey.arrowDown: TraversalDirection.down,
    LogicalKeyboardKey.arrowLeft: TraversalDirection.left,
    LogicalKeyboardKey.arrowRight: TraversalDirection.right,
  };

  static final _dpadActivateKeys = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.gameButtonA,
  };

  ModalRoute<Object?>? _route;

  /// A page under the player can take focus after the player opened: a late `autofocus` on the dashboard, once
  /// SyncPlay pushed the player while its sheet was closing. The remote then drove that hidden page and never the
  /// player, so focus that lands outside the player's route while it is on top comes back to the controls.
  void _keepFocusInPlayer() {
    final route = _route;
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (!mounted || route == null || focusContext == null || !route.isCurrent || !_isTvRemote) {
      return;
    }
    if (identical(ModalRoute.of(focusContext), route)) {
      return;
    }
    toggleOverlay(value: true);
    _focusPlayPauseOnDpad();
  }

  void _focusPlayPauseOnDpad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isTvRemote) {
        _playPauseFocus.requestFocus();
      }
    });
  }

  /// D-pad (TV remotes, `--htpc`): the controls only show on hover or tap otherwise, so a remote could never reach
  /// them. Arrows/OK reveal them, arrows then move focus between them (the hotkey map would take arrows as
  /// seek/volume before focus traversal sees them), and Back hides them before it leaves the player.
  KeyEventResult _handleDpadKey(KeyEvent event) {
    if (!_isTvRemote || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final direction = _dpadDirections[key];
    final navigation = direction != null || _dpadActivateKeys.contains(key);
    if (!showOverlay) {
      if (!navigation) {
        return KeyEventResult.ignored;
      }
      if (event is KeyDownEvent) {
        toggleOverlay(value: true);
        _focusPlayPauseOnDpad();
      }
      return KeyEventResult.handled;
    }
    resetTimer();
    if (backKeys.contains(key)) {
      if (event is KeyDownEvent) {
        toggleOverlay(value: false);
      }
      return KeyEventResult.handled;
    }
    if (navigation && !_overlayFocus.hasFocus) {
      _playPauseFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (direction != null) {
      FocusManager.instance.primaryFocus?.focusInDirection(direction);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // --- Touch Gesture Handlers (Mobile) ---

  void _handleDoubleTapDown(TapDownDetails details) {
    final doubleTapSeekEnabled = ref.read(videoPlayerSettingsProvider.select((value) => value.enableDoubleTapSeek));
    if (doubleTapSeekEnabled) {
      _doubleTapPosition = details.globalPosition;
    }
  }

  void _handleDoubleTapSeek() {
    final doubleTapSeekEnabled = ref.read(videoPlayerSettingsProvider.select((value) => value.enableDoubleTapSeek));
    if (!doubleTapSeekEnabled) return;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final tapX = _doubleTapPosition?.dx ?? screenWidth / 2;
    final zoneThird = screenWidth / 3;

    if (tapX < zoneThird) {
      seekBackWithIndicator();
    } else if (tapX > zoneThird * 2) {
      seekForwardWithIndicator();
    } else {
      ref.read(videoPlayerProvider.notifier).userPlayOrPause();
    }
    _doubleTapPosition = null;
  }

  void _handleLongPressStart(LongPressStartDetails details) {
    final settings = ref.read(videoPlayerSettingsProvider);
    final isPlaying = ref.read(mediaPlaybackProvider.select((value) => value.playing));
    if (settings.enableSpeedBoost && isPlaying) {
      _activateSpeedBoost();
    }
  }

  void _handleLongPressEnd(LongPressEndDetails details) {
    _deactivateSpeedBoost();
  }

  Future<void> _handleVerticalDragStart(DragStartDetails details) async {
    final settings = ref.read(videoPlayerSettingsProvider);
    if (!settings.enableEdgeGestures) return;

    final size = MediaQuery.sizeOf(context);
    final y = details.localPosition.dy;
    // Safety margin of 10% top/bottom to avoid accidental system gestures (notification tray, home bar)
    if (y < size.height * 0.1 || y > size.height * 0.9) {
      _vDragSide = null;
      return;
    }

    final isLeft = details.localPosition.dx < size.width / 2;
    final isBrightness = settings.reverseEdgeGestures ? !isLeft : isLeft;

    _vDragSide = isBrightness ? 'brightness' : 'volume';

    if (isBrightness) {
      _vDragStartValue = settings.screenBrightness ?? 1.0;
    } else {
      final currentVolume = ({TargetPlatform.android, TargetPlatform.iOS}.contains(defaultTargetPlatform))
          ? (await VolumeController.instance.getVolume())
          : settings.volume / 100;
      _vDragStartValue = currentVolume;
    }
    _vDragLastValue = _vDragStartValue;
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details) {
    if (_vDragSide == null || _vDragStartValue == null) return;

    final screenHeight = MediaQuery.sizeOf(context).height;
    // Slide up to increase, down to decrease.
    // details.delta.dy is positive when sliding down.
    final delta = -details.primaryDelta! / (screenHeight * 0.7); // 70% of screen height for full range
    final newValue = (_vDragLastValue! + delta).clamp(0.0, 1.0);

    if (newValue == _vDragLastValue) return;
    _vDragLastValue = newValue;

    if (_vDragSide == 'brightness') {
      ref.read(videoPlayerSettingsProvider.notifier).setScreenBrightness(newValue);
    } else {
      ref.read(videoPlayerSettingsProvider.notifier).setVolume(newValue * 100);
    }
  }

  void _handleVerticalDragEnd(DragEndDetails details) {
    _vDragSide = null;
    _vDragStartValue = null;
    _vDragLastValue = null;
  }

  void _toggleSubtitles() {
    final playbackModel = ref.read(playBackModel);
    final player = ref.read(videoPlayerProvider);
    final subStreams = playbackModel?.subStreams;

    if (subStreams == null || subStreams.isEmpty) return;

    // Filter out the "off" track (index == -1)
    final availableSubtitles = subStreams.where((s) => s.index != -1).toList();
    if (availableSubtitles.isEmpty) return;

    final currentIndex = playbackModel?.mediaStreams?.defaultSubStreamIndex ?? -1;
    if (currentIndex != -1) {
      // Subtitles are ON -> Turn OFF and remember this index
      _lastSelectedSubtitleIndex = currentIndex;
      _setSubtitleTrack(SubStreamModel.no(), playbackModel, player);
    } else {
      // Subtitles are OFF -> Turn ON
      if (_lastSelectedSubtitleIndex != null) {
        // Use the last selected index
        final lastSub = subStreams.firstWhere(
          (s) => s.index == _lastSelectedSubtitleIndex,
          orElse: () => availableSubtitles.first,
        );
        _setSubtitleTrack(lastSub, playbackModel, player);
      } else if (availableSubtitles.length == 1) {
        // If only one subtitle is available, just use it
        _setSubtitleTrack(availableSubtitles.first, playbackModel, player);
      } else {
        // Multiple subtitles and no last selection -> Show selection dialog
        showSubSelection(context).then((_) {
          final newModel = ref.read(playBackModel);
          final selectedIndex = newModel?.mediaStreams?.defaultSubStreamIndex;
          if (selectedIndex != null && selectedIndex != -1) {
            _lastSelectedSubtitleIndex = selectedIndex;
          }
        });
      }
    }
  }

  void _setSubtitleTrack(SubStreamModel subModel, PlaybackModel? playbackModel, dynamic player) async {
    if (playbackModel == null) return;
    // Maktep: a manual subtitle toggle wins over smart re-evaluation.
    ref.read(manualSubtitleOverrideProvider.notifier).markManualSubtitle();
    final newModel = await playbackModel.setSubtitle(subModel, player);
    ref.read(playBackModel.notifier).update((state) => newModel);
    if (newModel != null) {
      await ref.read(playbackModelHelper).shouldReload(newModel);
    }
  }

  bool _onKey(VideoHotKeys value) {
    final mediaSegments = ref.read(playBackModel.select((value) => value?.mediaSegments));
    final position = ref.read(mediaPlaybackProvider).position;
    final playing = ref.read(mediaPlaybackProvider.select((value) => value.playing));
    final subtitlesEnabled =
        ref.read(playBackModel)?.mediaStreams?.defaultSubStreamIndex != null &&
        ref.read(playBackModel)!.mediaStreams!.defaultSubStreamIndex != -1;

    MediaSegment? segment = mediaSegments?.atPosition(position);

    final volume = ref.read(videoPlayerSettingsProvider.select((value) => value.volume));

    switch (value) {
      case VideoHotKeys.playPause:
        if (_speedBoostActive) {
          return false;
        }
        ref.read(videoPlayerProvider.notifier).userPlayOrPause();
        return true;
      case VideoHotKeys.volumeUp:
        resetTimer();
        ref.read(videoPlayerSettingsProvider.notifier).steppedVolume(5);
        return true;
      case VideoHotKeys.volumeDown:
        resetTimer();
        ref.read(videoPlayerSettingsProvider.notifier).steppedVolume(-5);
        return true;
      case VideoHotKeys.speedUp:
        resetTimer();
        ref.read(videoPlayerSettingsProvider.notifier).steppedSpeed(0.1);
        return true;
      case VideoHotKeys.speedDown:
        resetTimer();
        ref.read(videoPlayerSettingsProvider.notifier).steppedSpeed(-0.1);
        return true;
      case VideoHotKeys.fullScreen:
        fullScreenHelper.toggleFullScreen(ref);
        return true;
      case VideoHotKeys.skipMediaSegment:
        if (segment != null) {
          skipToSegmentEnd(segment, null);
        }
        return true;
      case VideoHotKeys.exit:
        if (ModalRoute.of(context)?.isCurrent == true) {
          closePlayer();
          return true;
        }
        return false;

      case VideoHotKeys.mute:
        if (volume != 0) {
          previousVolume = volume;
        }
        ref.read(videoPlayerSettingsProvider.notifier).setVolume(volume == 0 ? (previousVolume ?? 100) : 0);
        return true;
      case VideoHotKeys.nextVideo:
        loadNextVideo(ref)?.call();
        return true;
      case VideoHotKeys.prevVideo:
        loadPreviousVideo(ref)?.call();
        return true;
      case VideoHotKeys.nextChapter:
        ref.read(videoPlayerSettingsProvider.notifier).nextChapter();
        return true;
      case VideoHotKeys.prevChapter:
        ref.read(videoPlayerSettingsProvider.notifier).prevChapter();
        return true;
      case VideoHotKeys.toggleSubtitles:
        _toggleSubtitles();
        return true;
      case VideoHotKeys.subtitleOffsetBackward:
        if (!subtitlesEnabled) return false;
        ref.read(subtitleTimingOffsetProvider.notifier).update((state) => state + const Duration(milliseconds: -250));
        ref.read(videoPlayerProvider).shiftSubtitleOffset(const Duration(milliseconds: -250));
        return true;
      case VideoHotKeys.subtitleOffsetForward:
        if (!subtitlesEnabled) return false;
        ref.read(subtitleTimingOffsetProvider.notifier).update((state) => state + const Duration(milliseconds: 250));
        ref.read(videoPlayerProvider).shiftSubtitleOffset(const Duration(milliseconds: 250));
        return true;
      case VideoHotKeys.seekForwardInstant:
        final seekForwardSeconds = ref.read(
          userProvider.select((value) => value?.userSettings?.skipForwardDuration.inSeconds ?? 30),
        );
        seekForward(ref, seconds: seekForwardSeconds);
        return true;
      case VideoHotKeys.seekBackInstant:
        final seekBackSeconds = ref.read(
          userProvider.select((value) => value?.userSettings?.skipBackDuration.inSeconds ?? 30),
        );
        seekBack(ref, seconds: seekBackSeconds);
        return true;
      case VideoHotKeys.stepForward:
        playing ? ref.read(videoPlayerProvider.notifier).userPlayOrPause() : stepForward(ref);
        return true;
      case VideoHotKeys.stepBack:
        playing ? ref.read(videoPlayerProvider.notifier).userPlayOrPause() : stepBack(ref);
        return true;
      default:
        return false;
    }
  }
}

/// "Arrêter" in the top bar: stops playback and closes the player.
class StopPlaybackButton extends StatelessWidget {
  final VoidCallback onPressed;

  const StopPlaybackButton({required this.onPressed, super.key});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.localized.playerStopPlayback,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.35)),
        ),
        onPressed: onPressed,
        child: Text(context.localized.stop),
      ),
    );
  }
}
