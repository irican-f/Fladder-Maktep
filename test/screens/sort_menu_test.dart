import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/screens/library_search/widgets/sort_menu.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/widgets/shared/menu_item_focus.dart';
import 'package:fladder/widgets/shared/stops_at_bottom.dart';

const _key = Key('sort-menu-test');

Future<ProviderContainer> _pump(WidgetTester tester, {bool remote = false}) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        builder: (context, child) => remote ? _tv(child!) : child!,
        locale: const Locale('fr'),
        localizationsDelegates: FladderLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: Center(child: SortMenu(uniqueKey: _key)),
        ),
      ),
    ),
  );
  return container;
}

Widget _tv(Widget child) => AdaptiveLayout(
  data: const AdaptiveLayoutModel(
    viewSize: ViewSize.television,
    layoutMode: LayoutMode.dual,
    inputDevice: InputDevice.dPad,
    platform: TargetPlatform.android,
    isDesktop: false,
    posterDefaults: PosterDefaults(size: 300, ratio: 0.55),
    controller: {},
    sideBarWidth: 0,
    topBarHeight: 0,
    statusBarHeight: 0,
  ),
  child: child,
);

/// The label of the menu item with a visible outline.
String? _outlined(WidgetTester tester) {
  for (final element in find.byType(MenuItemFocus).evaluate()) {
    final box = find.descendant(of: find.byWidget(element.widget), matching: find.byType(DecoratedBox)).evaluate();
    final border = ((box.first.widget as DecoratedBox).decoration as BoxDecoration).border as Border;
    if (border.top.color.a > 0) {
      final text = find.descendant(of: find.byWidget(element.widget), matching: find.byType(RichText)).evaluate();
      return text.map((e) => (e.widget as RichText).text.toPlainText()).firstWhere((text) => text.length > 1);
    }
  }
  return null;
}

void main() {
  testWidgets('remote: the menu opens on the current sort, outlined, and the outline follows', (tester) async {
    final container = await _pump(tester, remote: true);
    final sub = container.listen(librarySearchProvider(_key), (_, _) {});
    addTearDown(sub.close);
    container
        .read(librarySearchProvider(_key).notifier)
        .setSorting(SortingOptions.releaseDate, SortingOrder.descending);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Trier'));
    await tester.pumpAndSettle();
    final current = _outlined(tester);
    expect(current, startsWith('Date de sortie'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(_outlined(tester), isNot(current));
    expect(_outlined(tester), isNotNull);
  });

  testWidgets('remote: Down on the last item of a pane does not jump to the pane beside it', (tester) async {
    final left = FocusNode();
    final right = [FocusNode(), FocusNode()];
    for (final node in [left, ...right]) {
      addTearDown(node.dispose);
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            Align(
              alignment: Alignment.bottomCenter,
              child: Focus(focusNode: left, child: const SizedBox(width: 100, height: 50)),
            ),
            StopsAtBottom(
              child: Column(
                children: [
                  for (final node in right) Focus(focusNode: node, child: const SizedBox(width: 100, height: 50)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    right.first.requestFocus();
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(right.last.hasFocus, isTrue);
    }
    // Sideways still goes there.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(left.hasFocus, isTrue);
  });

  testWidgets('direction button is activatable through semantics and flips the order', (tester) async {
    final semantics = tester.ensureSemantics();
    final container = await _pump(tester);
    final sub = container.listen(librarySearchProvider(_key), (_, _) {});
    addTearDown(sub.close);

    tester.semantics.tap(find.semantics.byLabel('Inverser le sens : A → Z'));
    await tester.pumpAndSettle();

    expect(container.read(librarySearchProvider(_key)).filters.sortOrder, SortingOrder.descending);
    expect(find.text('Z → A'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the menu is the shared popup menu: focus inside it, ticked option selected, Back closes', (
    tester,
  ) async {
    await _pump(tester);

    await tester.tap(find.text('Trier : Nom ▾'));
    await tester.pumpAndSettle();

    expect(find.byType(PopupMenuItem), findsWidgets);
    expect(ModalRoute.of(FocusManager.instance.primaryFocus!.context!), isA<PopupRoute>());
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.text('Le plus utile'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem), findsNothing);
  });

  testWidgets('picking applies and closes; picking the ticked option flips the direction', (tester) async {
    final container = await _pump(tester);
    final sub = container.listen(librarySearchProvider(_key), (_, _) {});
    addTearDown(sub.close);

    await tester.tap(find.text('Trier : Nom ▾'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nom').last);
    await tester.pumpAndSettle();

    expect(find.byType(PopupMenuItem), findsNothing);
    expect(container.read(librarySearchProvider(_key)).filters.sortOrder, SortingOrder.descending);
  });
}
