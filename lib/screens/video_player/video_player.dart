import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/models/media_playback_model.dart';
import 'package:fladder/models/playback/playback_error.dart';
import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/models/playback/tv_playback_model.dart';
import 'package:fladder/providers/settings/video_player_settings_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/screens/shared/media/components/item_logo.dart';
import 'package:fladder/screens/video_player/components/video_player_guide_wrapper.dart';
import 'package:fladder/screens/video_player/components/video_player_next_wrapper.dart';
import 'package:fladder/screens/video_player/video_player_controls.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/fladder_image.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/themes_data.dart';
import 'package:fladder/widgets/shared/ambient_blur.dart';
import 'package:fladder/widgets/shared/back_intent_dpad.dart';

class VideoPlayer extends ConsumerStatefulWidget {
  const VideoPlayer({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _VideoPlayerState();
}

class _VideoPlayerState extends ConsumerState<VideoPlayer> with WidgetsBindingObserver {
  double lastScale = 0.0;

  late PlaybackModel? currentPlaybackModel = ref.read(playBackModel);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    //Don't manage the wakelock on desktop focus loss
    if (!(AdaptiveLayout.of(context).isDesktop || kIsWeb)) {
      if (state == AppLifecycleState.resumed) {
        // Android drops the keep-screen-on flag on resume; re-apply it.
        ref.read(videoPlayerProvider).reassertWakelock();
      }
    }
  }

  @override
  void deactivate() {
    // Capture the notifier synchronously while the consumer element is
    // still alive, then defer the mutation to the next microtask to
    // avoid "Tried to modify a provider while the widget tree was
    // building" when deactivate runs inside a parent rebuild.
    try {
      final notifier = ref.read(mediaPlaybackProvider.notifier);
      final currentPlaybackState = ref.read(mediaPlaybackProvider).state;
      if (currentPlaybackState == VideoPlayerState.fullScreen) {
        Future.microtask(() {
          try {
            notifier.update((state) => state.copyWith(state: VideoPlayerState.minimized));
          } catch (_) {
            // ProviderContainer may already be torn down.
          }
        });
      }
    } catch (_) {
      // ProviderContainer may already be torn down (app shutdown).
    }
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      ref.read(isVideoPlayerRouteOpenProvider.notifier).state = true;
      ref.read(mediaPlaybackProvider.notifier).update((state) => state.copyWith(state: VideoPlayerState.fullScreen));
      final orientations = ref.read(videoPlayerSettingsProvider.select((value) => value.allowedOrientations));
      SystemChrome.setPreferredOrientations(
        orientations?.isNotEmpty == true ? orientations!.toList() : DeviceOrientation.values,
      );
      return ref.read(videoPlayerSettingsProvider.notifier).setSavedBrightness();
    });
  }

  @override
  Widget build(BuildContext context) {
    final fillScreen = ref.watch(videoPlayerSettingsProvider.select((value) => value.fillScreen));
    final videoFit = ref.watch(videoPlayerSettingsProvider.select((value) => value.videoFit));
    final padding = MediaQuery.of(context).padding;

    final playerController = ref.watch(videoPlayerProvider.select((value) => value));

    // Watch playbackModel type changes to switch between normal
    // players. Guard with `mounted`: this listener can fire from an
    // async callback (e.g. media-kit's loadVideo Future) that resolves
    // after the player route has been popped/disposed - calling
    // setState then triggers a "_lifecycleState != defunct" assertion.
    ref.listen(playBackModel, (previous, next) {
      if (!mounted || next == null) {
        return;
      }
      if (previous.runtimeType != next.runtimeType) {
        setState(() {
          currentPlaybackModel = next;
        });
      }
    });

    ref.listen(videoPlayerSettingsProvider.select((value) => value.allowedOrientations), (previous, next) {
      if (!mounted || previous == next) {
        return;
      }
      SystemChrome.setPreferredOrientations(next?.isNotEmpty == true ? next!.toList() : DeviceOrientation.values);
    });

    final playerState = ref.watch(mediaPlaybackProvider.select((v) => v.state));
    final errorPlaying = ref.watch(mediaPlaybackProvider.select((v) => v.errorPlaying));
    final preparing = ref.watch(mediaPlaybackProvider.select((v) => v.preparing));

    final player = playerState == VideoPlayerState.disposed
        ? const SizedBox.shrink()
        : Padding(
            padding: fillScreen ? EdgeInsets.zero : EdgeInsets.only(left: padding.left, right: padding.right),
            child: playerController.videoWidget(
              const Key("VideoPlayer"),
              fillScreen
                  ? (MediaQuery.of(context).orientation == Orientation.portrait ? videoFit : BoxFit.cover)
                  : videoFit,
            ),
          );

    // Samsung AVPlay draws on a plane behind the page: nothing between the route and the video may paint over it.
    final backdrop = playerController.drawsBehindPage ? Colors.transparent : Colors.black;

    return BackIntentDpad(
      child: Material(
        color: backdrop,
        child: Theme(
          data: ThemesData.of(context).dark,
          child: Container(
            color: backdrop,
            child: GestureDetector(
              onScaleUpdate: (details) {
                lastScale = details.scale;
              },
              onScaleEnd: (details) {
                if (lastScale < 1.0) {
                  ref.read(videoPlayerSettingsProvider.notifier).setFillScreen(false, context: context);
                } else if (lastScale > 1.0) {
                  ref.read(videoPlayerSettingsProvider.notifier).setFillScreen(true, context: context);
                }
                lastScale = 0.0;
              },
              child: Stack(
                children: [
                  if (!kIsWeb && ref.watch(videoPlayerSettingsProvider.select((value) => value.ambientBlur)))
                    AmbientBlur(
                      child:
                          playerController.videoWidget(const Key("VideoPlayerBlur"), BoxFit.cover) ??
                          const SizedBox.shrink(),
                    ),
                  switch (currentPlaybackModel) {
                    TvPlaybackModel _ => VideoPlayerGuideWrapper(
                      key: const Key("VideoPlayerGuideWrapper"),
                      backdrop: backdrop,
                      child: player,
                    ),
                    _ => VideoPlayerNextWrapper(
                      video: player,
                      controlsBuilder: (nextUpVisible) => DesktopControls(nextUpVisible: nextUpVisible),
                      overlays: [
                        if (preparing && !errorPlaying) const _VideoLoadingWidget(),
                        if (errorPlaying) const _VideoErrorWidget(),
                      ],
                    ),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown from a load until the video is ready: the item's image, its title and a back button.
class _VideoLoadingWidget extends ConsumerWidget {
  const _VideoLoadingWidget();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(mediaPlaybackProvider.select((value) => value.preparingItem));
    final textTheme = Theme.of(context).textTheme;
    final titleStyle = textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600);
    final image =
        item?.getPosters?.backDrop?.firstOrNull ??
        item?.images?.backDrop?.firstOrNull ??
        item?.getPosters?.primary ??
        item?.images?.primary;
    final (title, subtitle) = switch (item) {
      EpisodeModel episode => (
        episode.seriesName ?? episode.name,
        context.localized.playerEpisodeLine(episode.season, episode.episode, episode.name),
      ),
      _ => (item?.name ?? '', null),
    };
    // Once AVPlay plays, its picture behind the page must show through.
    final drawsBehindPage = ref.watch(videoPlayerProvider.select((value) => value)).drawsBehindPage;
    final playing = ref.watch(mediaPlaybackProvider.select((value) => value.playing));
    return ColoredBox(
      color: drawsBehindPage && playing ? Colors.transparent : Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (image != null)
            FladderImage(image: image, imageErrorBuilder: (context, error, stackTrace) => const SizedBox.shrink()),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black38, Colors.black87],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topLeft,
                child: IconButton.filledTonal(
                  autofocus: AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad,
                  tooltip: context.localized.goBack,
                  // Same exit as the controls: their PopScope stops playback, then the route pops.
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    if (item?.getPosters?.logo != null)
                      ItemLogo(item: item!, textStyle: titleStyle)
                    else
                      Text(title, style: titleStyle, maxLines: 2),
                    if (subtitle != null) Text(subtitle, style: textTheme.titleMedium, maxLines: 2),
                    Semantics(
                      liveRegion: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 10,
                        children: [
                          const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 3)),
                          Text(context.localized.playerPreparingVideo, style: textTheme.bodyLarge),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoErrorWidget extends ConsumerStatefulWidget {
  const _VideoErrorWidget();

  @override
  ConsumerState<_VideoErrorWidget> createState() => _VideoErrorWidgetState();
}

class _VideoErrorWidgetState extends ConsumerState<_VideoErrorWidget> {
  final _actionFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // autofocus alone loses to the controls, which already hold focus: take it once the card is built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad) {
        _actionFocus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _actionFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canRetry = ref.watch(playBackModel.select((value) => value != null));
    final reason = ref.watch(mediaPlaybackProvider.select((value) => value.errorReason));
    final message = [
      switch (reason) {
        PlaybackErrorReason.server => context.localized.playbackErrorServer,
        PlaybackErrorReason.network => context.localized.playbackErrorNetwork,
        PlaybackErrorReason.format => context.localized.playbackErrorFormat,
        PlaybackErrorReason.unknown => null,
      },
      context.localized.playbackErrorAdvice,
    ].nonNulls.join(' ');
    return ColoredBox(
      color: Colors.black54,
      child: Center(
        child: Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  Text(
                    context.localized.playbackErrorTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      if (canRetry)
                        FilledButton(
                          focusNode: _actionFocus,
                          onPressed: () => ref.read(playbackModelHelper).retryCurrentItem(),
                          child: Text(context.localized.retry),
                        ),
                      FilledButton.tonal(
                        focusNode: canRetry ? null : _actionFocus,
                        // A pop request goes through the controls' PopScope, i.e. the normal exit: overlay
                        // cleanup (fullscreen off), stop playback (halting a SyncPlay group), then the route pops.
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: Text(context.localized.goBack),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
