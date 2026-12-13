import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/screens/library_search/widgets/sort_menu.dart';

const _key = Key('sort-menu-test');

Future<ProviderContainer> _pump(WidgetTester tester) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        locale: Locale('fr'),
        localizationsDelegates: FladderLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(child: SortMenu(uniqueKey: _key)),
        ),
      ),
    ),
  );
  return container;
}

void main() {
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
