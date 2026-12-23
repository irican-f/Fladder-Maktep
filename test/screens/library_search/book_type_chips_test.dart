import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/screens/library_search/widgets/book_type_chips.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/map_bool_helper.dart';
import 'package:fladder/util/poster_defaults.dart';

void main() {
  late Map<String, bool> tags;

  Future<void> pump(WidgetTester tester, Map<String, bool> initial, {double width = 960}) async {
    tester.view.physicalSize = Size(width, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tags = initial;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AdaptiveLayout(
            data: const AdaptiveLayoutModel(
              viewSize: ViewSize.television,
              layoutMode: LayoutMode.dual,
              inputDevice: InputDevice.dPad,
              platform: TargetPlatform.android,
              isDesktop: false,
              posterDefaults: PosterDefaults(size: 350, ratio: 0.55),
              controller: {},
              sideBarWidth: 0,
              topBarHeight: 0,
              statusBarHeight: 0,
            ),
            child: child!,
          ),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) =>
                  BookTypeChips(tags: tags, onChanged: (value) => setState(() => tags = value)),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  const all = {
    'BD': false,
    'Comics': false,
    'Light novel': false,
    'Manga': false,
    'Manhua': false,
    'Manhwa': false,
    'Papier': true,
    'Roman': false,
    'Webtoon': false,
  };

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  bool selected(WidgetTester tester, String label) =>
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, label)).selected;

  testWidgets('nothing without a typed book', (tester) async {
    await pump(tester, const {'Papier': false});
    expect(find.byType(FilterChip), findsNothing);
  });

  testWidgets('with the remote: several types, then all again', (tester) async {
    await pump(tester, const {'BD': false, 'Manga': false, 'Papier': true});
    expect(tester.widgetList<FilterChip>(find.byType(FilterChip)).map((e) => (e.label as Text).data), [
      'Tout',
      'Manga',
      'BD',
    ]);
    expect(selected(tester, 'Tout'), isTrue);
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.enter);
    expect(selected(tester, 'Manga'), isTrue);
    expect(selected(tester, 'Tout'), isFalse);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.enter);
    expect(tags.included, ['BD', 'Manga', 'Papier']);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.enter);
    expect(tags.included, ['Papier']);
    expect(selected(tester, 'Tout'), isTrue);
  });

  testWidgets('a narrow screen: a chip cut at the edge comes into view when tapped', (tester) async {
    await pump(tester, all, width: 360);
    final chip = find.widgetWithText(FilterChip, 'Webtoon');
    expect(tester.getRect(chip).right, greaterThan(360));
    await tester.tapAt(Offset(350, tester.getRect(chip).center.dy));
    await tester.pumpAndSettle();
    expect(tags.included, ['Papier', 'Webtoon']);
    expect(tester.getRect(chip).right, lessThanOrEqualTo(360));
  });

  testWidgets('a narrow screen: the focused chip comes into view', (tester) async {
    await pump(tester, all, width: 360);
    await press(tester, LogicalKeyboardKey.tab);
    for (var i = 0; i < 8; i++) {
      await press(tester, LogicalKeyboardKey.arrowRight);
    }
    final rect = tester.getRect(find.widgetWithText(FilterChip, 'Roman'));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(360));
    await press(tester, LogicalKeyboardKey.enter);
    expect(tags.included, ['Papier', 'Roman']);
  });

  testWidgets('languages beside the types, only when there are several', (tester) async {
    await pump(tester, const {'Français': false, 'Manga': false});
    expect(find.text('Français'), findsNothing);
    await pump(tester, const {'Anglais': false, 'Français': false, 'Manga': false, 'Papier': true});
    expect(tester.widgetList<FilterChip>(find.byType(FilterChip)).map((e) => (e.label as Text).data), [
      'Tout',
      'Manga',
      'Toutes',
      'Français',
      'Anglais',
    ]);
    await press(tester, LogicalKeyboardKey.tab);
    for (final _ in ['Manga', 'Toutes', 'Français', 'Anglais']) {
      await press(tester, LogicalKeyboardKey.arrowRight);
    }
    await press(tester, LogicalKeyboardKey.enter);
    await tester.tap(find.text('Manga'));
    await tester.pumpAndSettle();
    expect(tags.included, ['Anglais', 'Manga', 'Papier']);
    await tester.tap(find.text('Toutes'));
    await tester.pumpAndSettle();
    expect(tags.included, ['Manga', 'Papier']);
  });

  testWidgets('a narrow screen: the languages are under the types', (tester) async {
    await pump(tester, {...all, 'Français': false, 'Anglais': false}, width: 360);
    expect(
      tester.getTopLeft(find.widgetWithText(FilterChip, 'Toutes')).dy,
      greaterThan(tester.getTopLeft(find.widgetWithText(FilterChip, 'Tout')).dy),
    );
  });
}
