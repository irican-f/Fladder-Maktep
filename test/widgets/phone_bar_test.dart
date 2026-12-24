import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/widgets/navigation_scaffold/components/destination_model.dart';
import 'package:fladder/widgets/navigation_scaffold/components/phone_bar.dart';

const _all = HomeTabs.values;

List<HomeTabs> _without(Set<HomeTabs> tabs) => _all.where((tab) => !tabs.contains(tab)).toList();

void main() {
  group('who has a button', () {
    void check(List<HomeTabs> tabs, List<HomeTabs> shown, {required bool hasMore}) {
      final bar = phoneBarTabs(tabs);
      expect(bar.shown, shown);
      expect(bar.hasMore, hasMore);
    }

    test('3 and 5: all of them, in the order of the others', () {
      check(
        const [HomeTabs.dashboard, HomeTabs.favorites, HomeTabs.sync],
        const [HomeTabs.dashboard, HomeTabs.favorites, HomeTabs.sync],
        hasMore: false,
      );
      check(
        const [HomeTabs.dashboard, HomeTabs.favorites, HomeTabs.sync, HomeTabs.jellybot, HomeTabs.friends],
        const [HomeTabs.dashboard, HomeTabs.jellybot, HomeTabs.favorites, HomeTabs.sync, HomeTabs.friends],
        hasMore: false,
      );
    });

    test('one that comes after the start moves none of the others', () {
      const start = [HomeTabs.dashboard, HomeTabs.books, HomeTabs.favorites, HomeTabs.sync, HomeTabs.jellybot];
      final before = phoneBarTabs(start).shown;
      final after = phoneBarTabs([...start, HomeTabs.friends]).shown;
      expect(before.take(4), after);
    });

    test('6 and 9: four and Plus', () {
      const first = [HomeTabs.dashboard, HomeTabs.books, HomeTabs.jellybot, HomeTabs.notifications];
      check(_without({HomeTabs.friends, HomeTabs.myReviews, HomeTabs.jellybotLiveTv}), first, hasMore: true);
      expect(_all, hasLength(9));
      check(_all, first, hasMore: true);
    });

    test('no Livres, no JellyBot, no plugin: the next ones take their place', () {
      check(_without({HomeTabs.books}), const [
        HomeTabs.dashboard,
        HomeTabs.jellybot,
        HomeTabs.notifications,
        HomeTabs.favorites,
      ], hasMore: true);
      check(_without({HomeTabs.jellybot, HomeTabs.jellybotLiveTv}), const [
        HomeTabs.dashboard,
        HomeTabs.books,
        HomeTabs.notifications,
        HomeTabs.favorites,
      ], hasMore: true);
      check(_without({HomeTabs.notifications, HomeTabs.myReviews, HomeTabs.friends, HomeTabs.jellybotLiveTv}), const [
        HomeTabs.dashboard,
        HomeTabs.books,
        HomeTabs.jellybot,
        HomeTabs.favorites,
        HomeTabs.sync,
      ], hasMore: false);
    });
  });

  Future<void> pump(WidgetTester tester, {required HomeTabs open, VoidCallback? openMenu, List<HomeTabs> tabs = _all}) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(2)),
            child: Material(
              child: Center(
                child: SizedBox(
                  // The bar has a margin of 8 on each side.
                  width: 344,
                  height: 65,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: phoneBarButtons(
                      [
                        for (final tab in tabs)
                          DestinationModel(
                            label: tab.name,
                            icon: Icon(tab.icon),
                            selectedIcon: Icon(tab.selectedIcon),
                            route: tab.route,
                            badge: tab == HomeTabs.sync
                                ? const CircleAvatar(radius: 10, child: FittedBox(child: Text('3')))
                                : null,
                          ),
                        DestinationModel(label: 'Regarder ensemble', icon: const Icon(Icons.people)),
                      ],
                      open.route.routeName,
                      openMenu: openMenu ?? () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('360 dp wide with the largest font: five targets of 48 at least, each with a name', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, open: HomeTabs.dashboard);
    expect(tester.takeException(), isNull);
    final targets = find.byType(InkWell);
    expect(targets, findsNWidgets(5));
    for (final target in targets.evaluate()) {
      expect(target.size!.width, greaterThanOrEqualTo(48));
      expect(target.size!.height, greaterThanOrEqualTo(48));
    }
    for (final name in ['dashboard', 'books', 'jellybot', 'notifications', 'Plus']) {
      expect(find.bySemanticsLabel(RegExp('^$name')), findsOneWidget);
    }
    semantics.dispose();
  });

  testWidgets('Plus opens the menu, shows the downloads under way, and is selected on a page of the menu', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var opened = 0;
    await pump(tester, open: HomeTabs.friends, openMenu: () => opened++);
    expect(find.text('3'), findsOneWidget);
    final more = find.bySemanticsLabel(RegExp('^Plus'));
    expect(tester.getSemantics(more), isSemantics(isSelected: true, isButton: true));
    await tester.tap(more);
    expect(opened, 1);
    await pump(tester, open: HomeTabs.books);
    expect(tester.getSemantics(find.bySemanticsLabel(RegExp('^Plus'))), isSemantics(isSelected: false));

    // Five in all: no Plus, and the badge is on its own button.
    await pump(tester, open: HomeTabs.dashboard, tabs: _all.take(5).toList());
    expect(find.bySemanticsLabel(RegExp('^Plus')), findsNothing);
    expect(find.text('3'), findsOneWidget);
    semantics.dispose();
  });
}
