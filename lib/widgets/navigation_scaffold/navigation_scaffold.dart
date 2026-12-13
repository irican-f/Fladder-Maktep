import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide ConnectionState;

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/items/audio_model.dart';
import 'package:fladder/models/media_playback_model.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/providers/window_title_provider.dart';
import 'package:fladder/routes/auto_router.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/screens/shared/animated_fade_size.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/nested_bottom_appbar.dart';
import 'package:fladder/screens/video_player/audio_player_full_screen.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/back_press_gate.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/tv_platform.dart';
import 'package:fladder/widgets/navigation_scaffold/components/destination_model.dart';
import 'package:fladder/widgets/navigation_scaffold/components/drawer_back_gesture.dart';
import 'package:fladder/widgets/navigation_scaffold/components/drawer_peek.dart';
import 'package:fladder/widgets/navigation_scaffold/components/fladder_app_bar.dart';
import 'package:fladder/widgets/navigation_scaffold/components/floating_player_bar.dart';
import 'package:fladder/widgets/navigation_scaffold/components/navigation_body.dart';
import 'package:fladder/widgets/navigation_scaffold/components/navigation_drawer.dart';
import 'package:fladder/widgets/shared/animated_visibility.dart';
import 'package:fladder/widgets/shared/hide_on_scroll.dart';
import 'package:fladder/widgets/shared/status_banners.dart';
import 'package:fladder/widgets/shared/tab_back_gesture.dart';
import 'package:fladder/widgets/split_area/split_area.dart';

class NavigationScaffold extends ConsumerStatefulWidget {
  final String? currentRouteName;
  final Widget? nestedChild;
  final List<DestinationModel> destinations;
  final GlobalKey<NavigatorState>? nestedNavigatorKey;
  const NavigationScaffold({
    this.currentRouteName,
    this.nestedChild,
    required this.destinations,
    this.nestedNavigatorKey,
    super.key,
  });

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _NavigationScaffoldState();
}

class _NavigationScaffoldState extends ConsumerState<NavigationScaffold> {
  final GlobalKey<ScaffoldState> _key = GlobalKey();
  final BackPressGate _backPressGate = BackPressGate();

  int get currentIndex =>
      widget.destinations.indexWhere((element) => element.route?.routeName == widget.currentRouteName);
  String get currentLocation => widget.currentRouteName ?? "Nothing";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((value) {
      ref.read(viewsProvider.notifier).fetchViews();
      context.router.addListener(() {
        _key.currentState?.closeDrawer();
      });
    });
  }

  @override
  void didUpdateWidget(covariant NavigationScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentRouteName != oldWidget.currentRouteName && currentIndex != -1) {
      Future.microtask(() {
        if (mounted) {
          ref.read(windowTitleProvider.notifier).clearStack();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final views = ref.watch(viewsProvider.select((value) => value.views));
    final playerState = ref.watch(mediaPlaybackProvider.select((value) => value.state));
    final currentItem = ref.watch(playBackModel.select((value) => value?.item));
    final showPlayerBar = playerState == VideoPlayerState.minimized;
    final showAudioFullScreen = playerState == VideoPlayerState.fullScreen && currentItem is AudioModel;
    final showAudioSidePanel = showAudioFullScreen && AdaptiveLayout.layoutModeOf(context) == LayoutMode.dual;
    final showAudioOverlay = showAudioFullScreen && !showAudioSidePanel;

    final isDesktop = AdaptiveLayout.of(context).isDesktop || kIsWeb;

    final mediaQuery = MediaQuery.of(context);

    final paddingOf = mediaQuery.padding;
    final viewPaddingOf = mediaQuery.viewPadding;

    final bottomPadding = isDesktop ? 12.0 : paddingOf.bottom;
    final bottomViewPadding = isDesktop ? 12.0 : viewPaddingOf.bottom;
    final isHomeScreen = currentIndex != -1;

    final calculatedBottomViewPadding = showPlayerBar
        ? floatingPlayerHeight(context) + bottomViewPadding
        : bottomViewPadding;

    final currentTab = HomeTabs.values.firstWhere(
      (tab) => tab.route.routeName == widget.currentRouteName,
      orElse: () => HomeTabs.dashboard,
    );

    final fullScreenChildRoute = fullScreenRoutes.contains(context.router.current.name);

    final drawer = !showAudioFullScreen && homeRoutes.any((element) => element.name.contains(currentLocation))
        ? NestedNavigationDrawer(
            toggleExpanded: (value) => _key.currentState?.closeDrawer(),
            views: views,
            destinations: widget.destinations,
            currentLocation: currentLocation,
            currentIndex: currentIndex,
          )
        : null;

    Widget buildMainScaffold(BuildContext scaffoldContext) {
      final scaffold = Scaffold(
        key: _key,
        appBar:
            fullScreenChildRoute ||
                (showAudioFullScreen && AdaptiveLayout.layoutModeOf(scaffoldContext) == LayoutMode.single)
            ? null
            : FladderAppBar(isDesktop: isDesktop, label: currentIndex == -1 ? "" : null),
        extendBodyBehindAppBar: true,
        resizeToAvoidBottomInset: false,
        extendBody: true,
        floatingActionButton:
            !showAudioFullScreen && AdaptiveLayout.layoutModeOf(scaffoldContext) == LayoutMode.single && isHomeScreen
            ? widget.destinations.elementAtOrNull(currentIndex)?.fabWidget
            : null,
        drawer: drawer != null ? DrawerBackGesture(child: drawer) : null,
        bottomNavigationBar: AdaptiveLayout.viewSizeOf(scaffoldContext) == ViewSize.television
            ? SizedBox(height: calculatedBottomViewPadding)
            : AnimatedVisibility(
                visible:
                    !showAudioFullScreen &&
                    (isHomeScreen && AdaptiveLayout.viewSizeOf(scaffoldContext) == ViewSize.phone),
                hiddenHeight: calculatedBottomViewPadding,
                duration: const Duration(milliseconds: 250),
                child: HideOnScroll(
                  controller: AdaptiveLayout.scrollOf(scaffoldContext, currentTab),
                  forceHide: !homeRoutes.any((element) => element.name.contains(currentLocation)),
                  child: NestedBottomAppBar(
                    child: SizedBox(
                      height: 65,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        // Route-less items ("Regarder ensemble") live in the drawer on phones.
                        children: widget.destinations
                            .where((destination) => destination.route != null)
                            .map(
                              (destination) => destination.toNavigationButton(
                                widget.currentRouteName == destination.route?.routeName,
                                false,
                                false,
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                ),
              ),
        body: widget.nestedChild != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  NavigationBody(
                    child: TabBackGesture(
                      enabled: !showAudioOverlay && currentIndex > 0 && context.router.stackData.length < 2,
                      onBack: () => widget.destinations.first.action!(),
                      child: widget.nestedChild!,
                    ),
                    parentContext: scaffoldContext,
                    currentIndex: currentIndex,
                    destinations: widget.destinations,
                    currentLocation: currentLocation,
                    drawerKey: _key,
                  ),
                  if (drawer != null && AdaptiveLayout.inputDeviceOf(scaffoldContext) == InputDevice.touch)
                    const DrawerEdgeBlocker(),
                ],
              )
            : null,
      );
      if (drawer == null) return scaffold;
      return DrawerPeek(drawer: drawer, canPeek: () => _key.currentState?.isDrawerOpen == false, child: scaffold);
    }

    final Widget audioOverlay = showAudioFullScreen
        ? const AudioPlayerFullScreen(key: ValueKey("audio_full_screen"))
        : const SizedBox.shrink();

    // Back-to-exit only where Back closes the app; web and desktop keep the plain pop on Accueil.
    // TVs too: their stores require Back on the first screen to leave the app.
    final backToExit = (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) || tvPlatform != TvPlatform.none;

    return PopScope(
      canPop: !backToExit && !showAudioOverlay && currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (showAudioOverlay) {
          return;
        }
        if (currentIndex != 0) {
          widget.destinations.first.action!();
          return;
        }
        if (!backToExit) {
          return;
        }
        if (_backPressGate.shouldExit(DateTime.now())) {
          if (tvPlatform != TvPlatform.none) {
            exitTvApp();
          } else {
            SystemNavigator.pop();
          }
        } else {
          FladderSnack.show(context.localized.pressBackAgainToExit, context: context);
        }
      },
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(
            child: MediaQuery(
              data: mediaQuery.copyWith(
                padding: paddingOf.copyWith(
                  bottom: showPlayerBar ? floatingPlayerHeight(context) + 12 + bottomPadding : bottomPadding,
                ),
                viewPadding: viewPaddingOf.copyWith(
                  top: mediaQuery.viewPadding.top,
                  bottom: calculatedBottomViewPadding,
                ),
              ),
              child: SplitArea(
                axis: Axis.horizontal,
                areas: [
                  Area(initialArea: 0.7),
                  Area(
                    initialArea: 0.3,
                    minArea: 0.2,
                    maxArea: 0.5,
                    constraints: const BoxConstraints(minWidth: 200, maxWidth: 500),
                  ),
                ],
                children: [
                  buildMainScaffold(context),
                  if (showAudioSidePanel) SizedBox(width: double.infinity, child: audioOverlay),
                ],
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: AnimatedFadeSize(
              child: SizedBox(
                width: double.infinity,
                child: showPlayerBar ? const FloatingPlayerBar() : const SizedBox.shrink(),
              ),
            ),
          ),
          if (showAudioOverlay)
            TabBackGesture(
              enabled: true,
              onBack: () => ref
                  .read(mediaPlaybackProvider.notifier)
                  .update((state) => state.copyWith(state: VideoPlayerState.minimized)),
              child: audioOverlay,
            ),
          if (!AdaptiveLayout.of(context).isDesktop)
            const Align(alignment: Alignment.topCenter, child: StatusBanners()),
        ],
      ),
    );
  }
}
