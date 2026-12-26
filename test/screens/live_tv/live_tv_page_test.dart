import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/providers/live_tv_opening_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/live_tv/live_tv_channels_screen.dart';
import 'package:fladder/screens/live_tv/widgets/live_tv_tile.dart';
import 'package:fladder/screens/video_player/components/live_tv_channel_browser.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/widgets/shared/enum_selection.dart';

import '../../regressions/support/harness.dart';

class _Channels extends JellybotLiveTvChannels {
  _Channels(this.channels);
  final List<LiveTvChannelDto> channels;
  @override
  Future<List<LiveTvChannelDto>> build() async => channels;
  @override
  Future<void> refresh() async {}
}

/// Answers when the test says so.
class _Opening extends LiveTvOpening {
  final opened = <String?>[];
  Completer<LiveTvOpened>? answer;

  @override
  Future<LiveTvOpened> open(LiveTvChannelDto channel, {bool Function()? stillWanted, bool died = false}) async {
    opened.add(channel.id);
    state = channel.id;
    final result = await (answer = Completer()).future;
    state = null;
    return result;
  }
}

/// As many as the real server has: 1,200 in German, 548 in French.
final _many = [
  for (var i = 0; i < 1748; i++)
    LiveTvChannelDto(
      id: 'c$i',
      name: '${i < 1200 ? 'DE' : 'FR'} CHANNEL ${i < 1200 ? i : i - 1200} (1)',
      language: i < 1200 ? 'de' : 'fr',
      category: i.isEven ? LiveTvChannelCategory.general : LiveTvChannelCategory.sports,
    ),
];

void main() {
  setUpBench();

  late ProviderContainer container;
  late _Opening opening;

  Future<void> pump(
    WidgetTester tester, {
    List<LiveTvChannelDto>? channels,
    InputDevice inputDevice = InputDevice.dPad,
    ViewSize viewSize = ViewSize.television,
    Size size = const Size(960, 540),
    Widget home = const JellybotLiveTvChannelsScreen(),
    bool freshStart = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (freshStart) SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        jellybotLiveTvChannelsProvider.overrideWith(() => _Channels(channels ?? _many)),
        liveTvOpeningProvider.overrideWith(() => opening = _Opening()),
      ],
    );
    addTearDown(container.dispose);
    container.read(userProvider.notifier).loginUser(benchAccount('http://127.0.0.1:1'));
    container
        .read(clientSettingsProvider.notifier)
        .update((settings) => settings.copyWith(selectedLocale: const Locale('fr')));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AdaptiveLayout(
            data: AdaptiveLayoutModel(
              viewSize: viewSize,
              layoutMode: LayoutMode.dual,
              inputDevice: inputDevice,
              platform: TargetPlatform.android,
              isDesktop: false,
              posterDefaults: const PosterDefaults(size: 350, ratio: 0.55),
              controller: const {},
              sideBarWidth: 0,
              topBarHeight: 0,
              statusBarHeight: 0,
            ),
            child: child!,
          ),
          home: Scaffold(body: home),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The settings are written after a moment.
    await tester.pump(const Duration(seconds: 2));
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key, {int times = 1}) async {
    for (var i = 0; i < times; i++) {
      await tester.sendKeyEvent(key);
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// The channel that has the focus, or null.
  String? focused() =>
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<LiveTvTile>()?.entry.name;
  bool searchHasFocus(WidgetTester tester) => tester
      .widget<TextField>(find.byType(TextField))
      .focusNode!
      .ancestors
      .where((node) => node.canRequestFocus)
      .first
      .hasPrimaryFocus;

  double offset(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;
  List<String> titles(WidgetTester tester) => [
    for (final title in ['Regardées récemment', 'Favoris', 'Toutes les chaînes'])
      if (find.text(title).evaluate().isNotEmpty) title,
  ];

  testWidgets("first visit: the app's language, the first channel focused, few tiles built", (tester) async {
    await pump(tester);
    expect(find.text('Langue : Français'), findsOneWidget);
    expect(find.text('Catégorie : Toutes'), findsOneWidget);
    expect(find.text('548 chaînes'), findsOneWidget);
    expect(titles(tester), ['Toutes les chaînes']);
    expect(focused(), 'FR CHANNEL 0');
    expect(find.byType(LiveTvTile, skipOffstage: false).evaluate().length, lessThan(60));
  });

  testWidgets('the language filter, with the remote; the choice is still there after a restart', (tester) async {
    await pump(tester);
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EnumBox>(), isNotNull);
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Allemand · 1200'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('1200 chaînes'), findsOneWidget);
    await pump(tester, freshStart: false);
    expect(find.text('Langue : Allemand'), findsOneWidget);
  });

  testWidgets('no filter without languages, nor with one category', (tester) async {
    await pump(
      tester,
      channels: [
        for (final name in ['A', 'B']) LiveTvChannelDto(id: name, name: name, category: LiveTvChannelCategory.news),
      ],
    );
    expect(find.byType(EnumBox), findsNothing);
    expect(find.text('2 chaînes'), findsOneWidget);
  });

  testWidgets('one Up moves one row; held, or Back once, goes to the search; Back again leaves', (tester) async {
    await pump(tester);
    await press(tester, LogicalKeyboardKey.arrowDown, times: 12);
    expect(focused(), 'FR CHANNEL 60');
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(focused(), 'FR CHANNEL 55');
    expect(offset(tester), greaterThan(1000));

    await press(tester, LogicalKeyboardKey.escape);
    expect(offset(tester), 0);
    expect(searchHasFocus(tester), isTrue);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse, reason: 'the page is left');

    // Android sends no key: it asks to leave the page.
    PopScope page() => tester.widget<PopScope>(find.byWidgetPredicate((widget) => widget is PopScope).first);
    expect(page().canPop, isTrue);
    await press(tester, LogicalKeyboardKey.arrowDown, times: 12);
    expect(page().canPop, isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect((offset(tester), searchHasFocus(tester), page().canPop), (0, true, true));

    await press(tester, LogicalKeyboardKey.arrowDown, times: 12);
    expect(offset(tester), greaterThan(1000));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 850)));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(offset(tester), 0);
    expect(searchHasFocus(tester), isTrue);
  });

  testWidgets('the search waits for a pause, then shows only what it finds', (tester) async {
    await pump(tester, inputDevice: InputDevice.pointer, viewSize: ViewSize.desktop, size: const Size(1400, 900));
    container.read(liveTvMemoriesProvider.notifier).toggleFavourite('c1200');
    await tester.pumpAndSettle();
    expect(titles(tester), ['Favoris', 'Toutes les chaînes']);
    await tester.enterText(find.byType(TextField), 'channel 54');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('548 chaînes'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    // 54 and 540 to 547.
    expect(find.text('9 chaînes'), findsOneWidget);
    expect(titles(tester), isEmpty);

    await tester.enterText(find.byType(TextField), 'de channel 7');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Aucune chaîne trouvée'), findsOneWidget);
    await tester.tap(find.text('Chercher dans toutes les chaînes'));
    await tester.pumpAndSettle();
    expect(find.text('Aucune chaîne trouvée'), findsNothing);
    expect(find.text('Langue : Toutes'), findsOneWidget);
  });

  testWidgets('a channel that opens shows it; not available: its message, and the focus stays', (tester) async {
    await pump(tester);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.enter);
    expect(opening.opened, ['c1201']);
    final ring = find.descendant(
      of: find.widgetWithText(LiveTvTile, 'FR CHANNEL 1'),
      matching: find.byType(CircularProgressIndicator),
    );
    expect(ring, findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    opening.answer!.complete(LiveTvOpened.unavailable);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining("Cette chaîne n'est pas disponible"), findsOneWidget);
    expect(ring, findsNothing);
    expect(focused(), 'FR CHANNEL 1');
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('OK held: favourite, marked and first on the page', (tester) async {
    await pump(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(opening.opened, isEmpty);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(titles(tester), ['Favoris', 'Toutes les chaînes']);
    expect(find.byIcon(IconsaxPlusBold.heart), findsNWidgets(2));
  });

  testWidgets('the ones watched last come first, and the first has the focus, whatever the filter', (tester) async {
    SharedPreferences.setMockInitialValues({
      'liveTv_server_user': '{"language":"fr","recent":["c3","c1210"],"favourites":["c5"]}',
    });
    await pump(tester, freshStart: false);
    expect(titles(tester), ['Regardées récemment', 'Favoris', 'Toutes les chaînes']);
    expect(focused(), 'DE CHANNEL 3');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focused(), 'DE CHANNEL 5');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focused(), 'FR CHANNEL 0');
  });

  testWidgets('a phone: two columns, the filters under the search', (tester) async {
    await pump(tester, inputDevice: InputDevice.touch, viewSize: ViewSize.phone, size: const Size(390, 800));
    final (first, second, third) = (
      tester.getRect(find.widgetWithText(LiveTvTile, 'FR CHANNEL 0')),
      tester.getRect(find.widgetWithText(LiveTvTile, 'FR CHANNEL 1')),
      tester.getRect(find.widgetWithText(LiveTvTile, 'FR CHANNEL 2')),
    );
    expect(first.top, second.top);
    expect(third.top, greaterThan(first.bottom));
    // The choice alone, or what there is to choose: short enough for one line.
    expect(find.text('Français'), findsOneWidget);
    expect(find.text('Catégorie'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in the player: the same channels, and the sheet stays when one is not available', (tester) async {
    await pump(
      tester,
      home: Builder(
        builder: (context) =>
            TextButton(onPressed: () => showLiveTvChannelBrowser(context), child: const Text('Chaînes ?')),
      ),
    );
    await tester.tap(find.text('Chaînes ?'));
    await tester.pumpAndSettle();
    expect(focused(), 'FR CHANNEL 0');
    await press(tester, LogicalKeyboardKey.enter);
    opening.answer!.complete(LiveTvOpened.unreachable);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining("La chaîne n'a pas pu s'ouvrir"), findsOneWidget);
    expect(find.byType(LiveTvChannelBrowser), findsOneWidget);
    await press(tester, LogicalKeyboardKey.enter);
    opening.answer!.complete(LiveTvOpened.playing);
    await tester.pumpAndSettle();
    expect(find.byType(LiveTvChannelBrowser), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });
}
