import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/theme.dart';
import 'package:fladder/util/themes_data.dart';

class AdaptiveColor extends ConsumerStatefulWidget {
  final Widget Function(ThemeData dark, ThemeData light) child;
  const AdaptiveColor({required this.child, super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => AdaptiveColorState();
}

class AdaptiveColorState extends ConsumerState<AdaptiveColor> with WidgetsBindingObserver {
  ColorScheme? _light;
  ColorScheme? _dark;

  Object? _cachedThemeKey;
  ThemeData? _cachedLightTheme;
  ThemeData? _cachedDarkTheme;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetchColors();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _fetchColors();
    }
  }

  Future<void> _fetchColors() async {
    try {
      final corePalette = await DynamicColorPlugin.getCorePalette();
      if (corePalette != null) {
        final light = corePalette.toColorScheme(brightness: Brightness.light);
        final dark = corePalette.toColorScheme(brightness: Brightness.dark);
        if (light == _light && dark == _dark) return;
        if (mounted) {
          setState(() {
            _light = light;
            _dark = dark;
          });
        }
        return;
      }
    } on PlatformException {
      if (kDebugMode) debugPrint('dynamic_color: Failed to obtain core palette.');
    }

    try {
      final accentColor = await DynamicColorPlugin.getAccentColor();
      if (accentColor != null && mounted) {
        final light = ColorScheme.fromSeed(seedColor: accentColor, brightness: Brightness.light);
        final dark = ColorScheme.fromSeed(seedColor: accentColor, brightness: Brightness.dark);
        if (light == _light && dark == _dark) return;
        setState(() {
          _light = light;
          _dark = dark;
        });
        return;
      }
    } on PlatformException {
      if (kDebugMode) debugPrint('dynamic_color: Failed to obtain accent color.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLinux = defaultTargetPlatform == TargetPlatform.linux;
    final themeColor = ref.watch(clientSettingsProvider.select((value) => value.themeColor));
    final schemeVariant = ref.watch(clientSettingsProvider.select((value) => value.schemeVariant));

    final themeKey = (_light, _dark, themeColor, schemeVariant, isLinux);
    if (_cachedThemeKey != themeKey || _cachedLightTheme == null || _cachedDarkTheme == null) {
      final baseLightTheme = themeColor == null
          ? FladderTheme.theme(_light ?? FladderTheme.defaultScheme(Brightness.light), schemeVariant)
          : FladderTheme.theme(themeColor.schemeLight, schemeVariant);

      final baseDarkTheme = themeColor == null
          ? FladderTheme.theme(_dark ?? FladderTheme.defaultScheme(Brightness.dark), schemeVariant)
          : FladderTheme.theme(themeColor.schemeDark, schemeVariant);

      _cachedLightTheme = isLinux
          ? baseLightTheme
          : FladderTheme.applyChineseFontToTheme(lightTheme: baseLightTheme, darkTheme: baseDarkTheme);

      _cachedDarkTheme =
          isLinux ? baseDarkTheme : FladderTheme.applyChineseFontToDarkTheme(darkTheme: baseDarkTheme);
      _cachedThemeKey = themeKey;
    }

    final lightTheme = _cachedLightTheme!;
    final darkTheme = _cachedDarkTheme!;

    return ThemesData(
      light: lightTheme,
      dark: darkTheme,
      child: widget.child(darkTheme, lightTheme),
    );
  }
}
