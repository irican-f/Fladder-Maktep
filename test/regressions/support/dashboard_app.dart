import 'dart:convert';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/home_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/recommended_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/util/themes_data.dart';

import 'fake_jellyfin_server.dart';
import 'harness.dart';

List<ItemBaseModel> _items(String prefix) => [
  for (final item in fakeItems(16, prefix: prefix))
    ItemBaseModel.fromBaseDto(BaseItemDto.fromJson(jsonDecode(jsonEncode(item)) as Map<String, dynamic>), null),
];

final _home = HomeModel(
  nextUp: _items('next'),
  recommendations: [for (var i = 0; i < 2; i++) RecommendedModel(name: Other('reco $i'), posters: _items('reco$i'))],
  popular: _items('popular'),
  genreRows: [for (var i = 0; i < 8; i++) RecommendedModel(name: Other('genre $i'), posters: _items('genre$i'))],
  topRated: _items('top'),
  loadedSections: DashboardSorting.values.toSet(),
);

class _LoadedDashboard extends DashboardNotifier {
  _LoadedDashboard(super.ref) {
    state = _home;
  }

  @override
  Future<void> refreshDashboard({Future<void>? userInformation}) async {}

  @override
  Future<void> refreshLoadedSections() async {}
}

class _Router extends RootStackRouter {
  _Router(this.page);

  final PageInfo page;

  @override
  List<AutoRoute> get routes => [AutoRoute(page: page, initial: true)];
}

/// The real Accueil with 13 loaded rows.
Widget dashboardApp(
  SharedPreferences preferences, {
  Key? key,
  InputDevice inputDevice = InputDevice.pointer,
  List<Override> overrides = const [],
}) => pageApp(
  DashboardRoute.page,
  preferences,
  key: key,
  inputDevice: inputDevice,
  overrides: [dashboardProvider.overrideWith(_LoadedDashboard.new), ...overrides],
);

/// A real page of the app.
Widget pageApp(
  PageInfo page,
  SharedPreferences preferences, {
  Key? key,
  InputDevice inputDevice = InputDevice.pointer,
  bool phone = false,
  List<Override> overrides = const [],
}) => ProviderScope(
  key: key,
  overrides: [
    sharedPreferencesProvider.overrideWithValue(preferences),
    syncProvider.overrideWith((ref) => NoSync()),
    ...overrides,
  ],
  child: AdaptiveLayout(
    data: AdaptiveLayoutModel(
      viewSize: phone ? ViewSize.phone : ViewSize.desktop,
      layoutMode: phone ? LayoutMode.single : LayoutMode.dual,
      inputDevice: inputDevice,
      platform: TargetPlatform.windows,
      isDesktop: true,
      posterDefaults: const PosterDefaults(size: 350, ratio: 0.55),
      controller: const {},
      sideBarWidth: 0,
      topBarHeight: 0,
      statusBarHeight: 0,
    ),
    child: MaterialApp.router(
      locale: const Locale('fr'),
      localizationsDelegates: FladderLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: _Router(page).config(),
      builder: (context, child) => ThemesData(
        light: ThemeData.light(),
        dark: ThemeData.dark(),
        child: Material(child: child),
      ),
    ),
  ),
);
