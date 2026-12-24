import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/bootstrap/app_bootstrap.dart';
import 'package:fladder/bootstrap/platform/platform_app_wrapper.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/crash_log_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/routes/auto_router.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/application_info.dart';
import 'package:fladder/util/books/book_file_io.dart'
    if (dart.library.js_interop) 'package:fladder/util/books/book_file_web.dart';
import 'package:fladder/util/deep_link_helper.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/popup_back_gesture.dart';
import 'package:fladder/widgets/media_query_scaler.dart';
import 'package:fladder/widgets/pip_lifecycle_controller.dart';
import 'package:fladder/widgets/shared/adaptive_color.dart';
import 'package:fladder/widgets/shared/middle_mouse_autoscroll.dart';

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  final bootstrap = await bootstrapApplication(args);

  if (bootstrap.argumentsModel.htpcMode) {
    // Flutter leaves out keys without a device id, taken for a virtual keyboard: HDMI-CEC and network remotes, adb. The
    // focus then stayed invisible wherever it is only shown to a keyboard.
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
  }
  unawaited(
    deleteBookLeftovers().then(
      (_) =>
          trimPageCache(SharedHelper(sharedPreferences: bootstrap.sharedPreferences).bookViewSettings.loading.cacheMb),
    ),
  );

  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWith((ref) => bootstrap.sharedPreferences),
        applicationInfoProvider.overrideWith((ref) => bootstrap.applicationInfo),
        crashLogProvider.overrideWith((ref) => bootstrap.crashProvider),
        argumentsStateProvider.overrideWith((ref) => bootstrap.argumentsModel),
        syncProvider.overrideWith((ref) => SyncNotifier(ref, bootstrap.applicationDirectory)),
      ],
      child: AdaptiveLayoutBuilder(child: (context) => const Main()),
    ),
  );
}

class Main extends ConsumerWidget {
  const Main({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PlatformAppWrapper(
      builder: (context, autoRouter) {
        return _FladderApp(autoRouter: autoRouter);
      },
    );
  }
}

/// Flutter's web shortcuts scroll on the arrow keys, so a TV remote (htpc on web: Tizen, webOS) could never move
/// focus. Everywhere else arrows already move focus, as they do here.
final _webRemoteShortcuts = <ShortcutActivator, Intent>{
  ...WidgetsApp.defaultShortcuts,
  const SingleActivator(LogicalKeyboardKey.arrowLeft): const DirectionalFocusIntent(TraversalDirection.left),
  const SingleActivator(LogicalKeyboardKey.arrowRight): const DirectionalFocusIntent(TraversalDirection.right),
  const SingleActivator(LogicalKeyboardKey.arrowUp): const DirectionalFocusIntent(TraversalDirection.up),
  const SingleActivator(LogicalKeyboardKey.arrowDown): const DirectionalFocusIntent(TraversalDirection.down),
};

class _FladderApp extends ConsumerStatefulWidget {
  const _FladderApp({required this.autoRouter});

  final AutoRouter autoRouter;

  @override
  ConsumerState<_FladderApp> createState() => _FladderAppState();
}

class _FladderAppState extends ConsumerState<_FladderApp> {
  static const _baseScrollBehavior = FladderScrollBehavior();
  static final _mouseDragScrollBehavior = _baseScrollBehavior.copyWith(
    dragDevices: {..._baseScrollBehavior.dragDevices, PointerDeviceKind.mouse},
  );

  late final RouterConfig<Object> _routerConfig = widget.autoRouter.config(
    navigatorObservers: () => [PopupBackGestureObserver()],
    deepLinkBuilder: deepLinkBuilder,
  );

  ThemeData? _lastSourceDarkTheme;
  ThemeData? _cachedAmoledDarkTheme;

  ThemeData _resolveDarkTheme(ThemeData darkTheme, bool amoledBlack) {
    if (!amoledBlack) return darkTheme;
    if (identical(_lastSourceDarkTheme, darkTheme) && _cachedAmoledDarkTheme != null) {
      return _cachedAmoledDarkTheme!;
    }
    _lastSourceDarkTheme = darkTheme;
    return _cachedAmoledDarkTheme = darkTheme.copyWith(
      scaffoldBackgroundColor: Colors.black,
      cardColor: Colors.black,
      canvasColor: Colors.black,
      colorScheme: darkTheme.colorScheme.copyWith(
        surface: Colors.black,
        surfaceContainerHighest: Colors.black,
        surfaceContainerLow: Colors.black,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(clientSettingsProvider.select((value) => value.themeMode));
    final amoledBlack = ref.watch(clientSettingsProvider.select((value) => value.amoledBlack));
    final mouseDrag = ref.watch(clientSettingsProvider.select((value) => value.mouseDragSupport));
    final language = ref.watch(
      clientSettingsProvider.select(
        (value) => value.selectedLocale ?? WidgetsBinding.instance.platformDispatcher.locale,
      ),
    );

    return AdaptiveColor(
      child: (darkTheme, lightTheme) => MaterialApp.router(
        theme: lightTheme,
        shortcuts: kIsWeb && ref.read(argumentsStateProvider).htpcMode ? _webRemoteShortcuts : null,
        scrollBehavior: mouseDrag ? _mouseDragScrollBehavior : _baseScrollBehavior,
        localizationsDelegates: FladderLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: language,
        localeResolutionCallback: (locale, supportedLocales) {
          const fallback = Locale('en');
          if (locale == null) return fallback;
          if (supportedLocales.contains(locale)) {
            return locale;
          }
          final matchByLanguage = supportedLocales.firstWhere(
            (l) => l.languageCode == locale.languageCode,
            orElse: () => fallback,
          );

          return matchByLanguage;
        },
        // ignore: deprecated_member_use
        builder: (context, child) => MaterialUiCompatibilityBridge(
          delegates: FladderLocalizations.legacyDelegates,
          child: MediaQueryScaler(
            child: LocalizationContextWrapper(
              child: PipLifecycleController(child: child ?? Container()),
              currentLocale: language,
            ),
            enable: ref.read(argumentsStateProvider).leanBackMode,
          ),
        ),
        debugShowCheckedModeBanner: false,
        darkTheme: _resolveDarkTheme(darkTheme, amoledBlack),
        themeMode: themeMode,
        routerConfig: _routerConfig,
      ),
    );
  }
}
