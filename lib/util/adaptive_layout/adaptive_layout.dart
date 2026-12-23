import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' hide ConnectionState;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/bootstrap/app_bootstrap.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/incognito_mode_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/debug_banner.dart';
import 'package:fladder/util/input_detector.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/util/resolution_checker.dart';

enum InputDevice {
  touch,
  pointer,
  dPad,
}

enum ViewSize {
  phone,
  tablet,
  desktop,
  television;

  const ViewSize();

  String label(BuildContext context) => switch (this) {
        ViewSize.phone => context.localized.phone,
        ViewSize.tablet => context.localized.tablet,
        ViewSize.desktop => context.localized.desktop,
        ViewSize.television => context.localized.television,
      };

  bool operator >(ViewSize other) => index > other.index;
  bool operator >=(ViewSize other) => index >= other.index;
  bool operator <(ViewSize other) => index < other.index;
  bool operator <=(ViewSize other) => index <= other.index;
}

enum LayoutMode {
  single,
  dual;

  const LayoutMode();

  String label(BuildContext context) => switch (this) {
        LayoutMode.single => context.localized.layoutModeSingle,
        LayoutMode.dual => context.localized.layoutModeDual,
      };

  bool operator >(ViewSize other) => index > other.index;
  bool operator >=(ViewSize other) => index >= other.index;
  bool operator <(ViewSize other) => index < other.index;
  bool operator <=(ViewSize other) => index <= other.index;
}

enum AdaptiveLayoutAspect {
  viewSize,
  layoutMode,
  inputDevice,
  sideBarWidth,
  topBarHeight,
  isDesktop,
  posterDefaults,
  scrollControllers,
}

class AdaptiveLayout extends InheritedModel<AdaptiveLayoutAspect> {
  final AdaptiveLayoutModel data;

  const AdaptiveLayout({
    super.key,
    required this.data,
    required super.child,
  });

  static AdaptiveLayoutModel of(BuildContext context) {
    final inherited = InheritedModel.inheritFrom<AdaptiveLayout>(context);
    assert(inherited != null, 'No AdaptiveLayout found in context');
    return inherited!.data;
  }

  static AdaptiveLayout? maybeOf(BuildContext context, {AdaptiveLayoutAspect? aspect}) {
    return InheritedModel.inheritFrom<AdaptiveLayout>(context, aspect: aspect);
  }

  static ViewSize layoutOf(BuildContext context) {
    final AdaptiveLayout? result = maybeOf(context, aspect: AdaptiveLayoutAspect.viewSize);
    return result!.data.viewSize;
  }

  static PosterDefaults poster(BuildContext context) {
    final AdaptiveLayout? result = maybeOf(context, aspect: AdaptiveLayoutAspect.posterDefaults);
    return result!.data.posterDefaults;
  }

  static ScrollController scrollOf(BuildContext context, HomeTabs tab) {
    // Scroll controllers map is stable for the lifetime of AdaptiveLayoutBuilder; avoid rebuilding on layout changes.
    final AdaptiveLayout? result = context.getInheritedWidgetOfExactType<AdaptiveLayout>();
    return result?.data.controller[tab] ?? ScrollController();
  }

  static bool isDesktop(BuildContext context) {
    final AdaptiveLayout? result = maybeOf(context, aspect: AdaptiveLayoutAspect.isDesktop);
    return result?.data.isDesktop ?? false;
  }

  static EdgeInsets adaptivePadding(BuildContext context, {double horizontalPadding = 12}) {
    final viewPadding = MediaQuery.paddingOf(context);
    final textDirection = Directionality.of(context);
    final sideBarWidth = maybeOf(context, aspect: AdaptiveLayoutAspect.sideBarWidth)?.data.sideBarWidth ?? 0;
    final directionalPadding = EdgeInsetsDirectional.only(
      start: sideBarWidth + horizontalPadding,
      end: horizontalPadding,
    ).resolve(textDirection);

    // Keep system safe-area insets physical; only app layout spacing should be directional.
    return EdgeInsets.only(
      left: viewPadding.left + directionalPadding.left,
      right: viewPadding.right + directionalPadding.right,
    );
  }

  static LayoutMode layoutModeOf(BuildContext context) =>
      maybeOf(context, aspect: AdaptiveLayoutAspect.layoutMode)!.data.layoutMode;
  static ViewSize viewSizeOf(BuildContext context) =>
      maybeOf(context, aspect: AdaptiveLayoutAspect.viewSize)!.data.viewSize;

  static InputDevice inputDeviceOf(BuildContext context) =>
      maybeOf(context, aspect: AdaptiveLayoutAspect.inputDevice)!.data.inputDevice;

  @override
  bool updateShouldNotify(AdaptiveLayout oldWidget) =>
      data != oldWidget.data ||
      data.topBarHeight != oldWidget.data.topBarHeight ||
      data.statusBarHeight != oldWidget.data.statusBarHeight ||
      data.isDesktop != oldWidget.data.isDesktop ||
      data.posterDefaults != oldWidget.data.posterDefaults;

  @override
  bool updateShouldNotifyDependent(AdaptiveLayout oldWidget, Set<AdaptiveLayoutAspect> dependencies) {
    for (final aspect in dependencies) {
      final changed = switch (aspect) {
        AdaptiveLayoutAspect.viewSize => data.viewSize != oldWidget.data.viewSize,
        AdaptiveLayoutAspect.layoutMode => data.layoutMode != oldWidget.data.layoutMode,
        AdaptiveLayoutAspect.inputDevice => data.inputDevice != oldWidget.data.inputDevice,
        AdaptiveLayoutAspect.sideBarWidth => data.sideBarWidth != oldWidget.data.sideBarWidth,
        AdaptiveLayoutAspect.topBarHeight =>
          data.topBarHeight != oldWidget.data.topBarHeight || data.statusBarHeight != oldWidget.data.statusBarHeight,
        AdaptiveLayoutAspect.isDesktop => data.isDesktop != oldWidget.data.isDesktop,
        AdaptiveLayoutAspect.posterDefaults => data.posterDefaults != oldWidget.data.posterDefaults,
        AdaptiveLayoutAspect.scrollControllers => !identical(data.controller, oldWidget.data.controller),
      };
      if (changed) return true;
    }
    return false;
  }
}

const defaultTitleBarHeight = 35.0;

class AdaptiveLayoutBuilder extends ConsumerStatefulWidget {
  final AdaptiveLayoutModel? adaptiveLayout;
  final Widget Function(BuildContext context) child;
  const AdaptiveLayoutBuilder({
    this.adaptiveLayout,
    required this.child,
    super.key,
  });

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _AdaptiveLayoutBuilderState();
}

class _AdaptiveLayoutBuilderState extends ConsumerState<AdaptiveLayoutBuilder> {
  List<LayoutPoints> layoutPoints = [
    LayoutPoints(start: 0, end: 599, type: ViewSize.phone),
    LayoutPoints(start: 600, end: 1919, type: ViewSize.tablet),
    LayoutPoints(start: 1920, end: 2560, type: ViewSize.desktop),
    LayoutPoints(start: 2561, end: double.infinity, type: ViewSize.television),
  ];
  late ViewSize viewSize = ViewSize.tablet;
  late LayoutMode layoutMode = LayoutMode.single;
  late TargetPlatform currentPlatform = defaultTargetPlatform;

  final Map<HomeTabs, ScrollController> scrollControllers = {
    for (var item in HomeTabs.values) item: ScrollController(),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      checkLeanBackMode();
    });
  }

  Future<void> checkLeanBackMode() async {
    if (ref.read(clientSettingsProvider).forceLeanBackMode) return;
    if (ref.read(argumentsStateProvider).leanBackMode || await resolveLeanBackEnabled()) {
      ref.read(clientSettingsProvider.notifier).setForceLeanBackMode(true);
    }
  }

  @override
  void dispose() {
    for (final controller in scrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    final width = MediaQuery.sizeOf(context).width;
    calculateLayout(width);
    calculateSize(width);
    super.didChangeDependencies();
  }

  bool get isDesktop {
    if (kIsWeb) return false;
    return [
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    ].contains(currentPlatform);
  }

  void calculateLayout([double? width]) {
    final w = width ?? MediaQuery.sizeOf(context).width;
    ViewSize? newType;
    for (var element in layoutPoints) {
      if (w > element.start && w < element.end) {
        newType = element.type;
      }
    }
    viewSize = newType ?? ViewSize.tablet;
  }

  void calculateSize([double? width]) {
    final w = width ?? MediaQuery.sizeOf(context).width;
    layoutMode = (w > 0 && w < 960) ? LayoutMode.single : LayoutMode.dual;
  }

  Widget? _cachedChildSubtree;

  @override
  void didUpdateWidget(covariant AdaptiveLayoutBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.child != widget.child || oldWidget.adaptiveLayout != widget.adaptiveLayout) {
      _cachedChildSubtree = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final arguments = ref.watch(argumentsStateProvider);
    final htpcMode = arguments.htpcMode;
    final isAndroidTV = arguments.leanBackMode;
    final acceptedLayouts =
        htpcMode ? {LayoutMode.dual} : ref.watch(homeSettingsProvider.select((value) => value.screenLayouts));
    final acceptedViewSizes =
        htpcMode ? {ViewSize.television} : ref.watch(homeSettingsProvider.select((value) => value.layoutStates));

    final selectedViewSize = selectAvailableOrSmaller<ViewSize>(viewSize, acceptedViewSizes, ViewSize.values);
    final selectedLayoutMode = selectAvailableOrSmaller<LayoutMode>(layoutMode, acceptedLayouts, LayoutMode.values);

    const posterDefaults = PosterDefaults(size: 350, ratio: 0.55);
    // Read only padding aspect (NOT MediaQuery.of) so keyboard viewInsets animations never rebuild root!
    final statusBarHeight = MediaQuery.paddingOf(context).top;

    final currentLayout = widget.adaptiveLayout ??
        AdaptiveLayoutModel(
          viewSize: selectedViewSize,
          layoutMode: selectedLayoutMode,
          inputDevice: InputDevice.pointer,
          platform: currentPlatform,
          isDesktop: isDesktop,
          sideBarWidth: 0,
          topBarHeight: 0,
          controller: scrollControllers,
          posterDefaults: posterDefaults,
          statusBarHeight: statusBarHeight,
        );

    final useAdditionalPadding = isDesktop || kIsWeb || isAndroidTV;

    final isOffline = ref.watch(offlineStateProvider);
    final isIncognitoMode = ref.watch(incognitoProvider);

    final hasStatusBanner = isOffline || isIncognitoMode;
    final bannerHeight = hasStatusBanner ? 32.0 : 0.0;

    final topPadding = isAndroidTV
        ? hasStatusBanner
            ? 21.0
            : 4.0
        : kIsWeb
            ? 12.0 + bannerHeight
            : defaultTitleBarHeight;

    // Cache the stable child subtree so switching inputDevice / bannerHeight does not re-invoke widget.child
    // unless a descendant explicitly subscribed to that aspect.
    final stableChild = _cachedChildSubtree ??= Builder(
      builder: (context) => isDesktop
          ? ResolutionChecker(
              child: widget.adaptiveLayout == null ? DebugBanner(child: widget.child(context)) : widget.child(context),
            )
          : widget.adaptiveLayout == null
              ? DebugBanner(child: widget.child(context))
              : widget.child(context),
    );

    return InputDetector(
      isDesktop: isDesktop,
      htpcMode: htpcMode,
      child: (input) => _AdaptiveMediaQueryOverride(
        input: input,
        useAdditionalPadding: useAdditionalPadding,
        topPadding: topPadding,
        bannerHeight: bannerHeight,
        statusBarHeight: statusBarHeight,
        child: AdaptiveLayout(
          data: currentLayout.copyWith(
            viewSize: selectedViewSize,
            layoutMode: selectedLayoutMode,
            inputDevice: input,
            platform: currentPlatform,
            isDesktop: isDesktop,
            controller: scrollControllers,
            posterDefaults: posterDefaults,
          ),
          child: stableChild,
        ),
      ),
    );
  }
}

/// Isolates the MediaQuery padding/navigationMode override so `AdaptiveLayoutBuilder`
/// itself only subscribes to `sizeOf`/`paddingOf` and never rebuilds on `viewInsets` ticks.
class _AdaptiveMediaQueryOverride extends StatelessWidget {
  const _AdaptiveMediaQueryOverride({
    required this.input,
    required this.useAdditionalPadding,
    required this.topPadding,
    required this.bannerHeight,
    required this.statusBarHeight,
    required this.child,
  });

  final InputDevice input;
  final bool useAdditionalPadding;
  final double topPadding;
  final double bannerHeight;
  final double statusBarHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    return MediaQuery(
      data: mediaQuery.copyWith(
        navigationMode: input == InputDevice.dPad ? NavigationMode.directional : NavigationMode.traditional,
        padding: useAdditionalPadding
            ? EdgeInsets.only(top: topPadding, bottom: 16)
            : mediaQuery.padding.copyWith(
                top: defaultTargetPlatform == TargetPlatform.iOS
                    ? math.max(24, bannerHeight + statusBarHeight)
                    : bannerHeight + statusBarHeight,
              ),
        viewPadding: useAdditionalPadding
            ? EdgeInsets.only(top: topPadding, bottom: 16)
            : mediaQuery.viewPadding.copyWith(top: mediaQuery.viewPadding.top + bannerHeight),
      ),
      child: child,
    );
  }
}
