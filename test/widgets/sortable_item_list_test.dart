import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/widgets/shared/sortable_item_list.dart';

class _Harness extends StatefulWidget {
  const _Harness();

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  List<String> items = ['a', 'b', 'c'];

  @override
  Widget build(BuildContext context) => SortableItemList<String>(
    items: items,
    itemBuilder: (item) => Text(item),
    onReorder: (reordered) => setState(() => items = reordered),
  );
}

Future<void> _pump(WidgetTester tester) => tester.pumpWidget(
  const MaterialApp(
    locale: Locale('fr'),
    localizationsDelegates: FladderLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: AdaptiveLayout(
      data: AdaptiveLayoutModel(
        viewSize: ViewSize.television,
        layoutMode: LayoutMode.single,
        inputDevice: InputDevice.dPad,
        platform: TargetPlatform.android,
        isDesktop: false,
        posterDefaults: PosterDefaults(size: 350, ratio: 0.55),
        controller: {},
        sideBarWidth: 0,
        topBarHeight: 0,
        statusBarHeight: 0,
      ),
      child: Scaffold(body: _Harness()),
    ),
  ),
);

List<String> _order(WidgetTester tester) => tester.state<_HarnessState>(find.byType(_Harness)).items;

/// The arrow with [tooltip] in the row of [item].
Finder _arrow(String item, String tooltip) => find.descendant(
  of: find.ancestor(of: find.text(item), matching: find.byType(Row)).first,
  matching: find.byTooltip(tooltip),
);

String? get _focusedLabel => FocusManager.instance.primaryFocus?.debugLabel;

void main() {
  testWidgets('arrows have tooltips and keep focus on the moved item', (tester) async {
    await _pump(tester);
    expect(find.byTooltip('Monter'), findsNWidgets(3));
    expect(find.byTooltip('Descendre'), findsNWidgets(3));

    await tester.tap(_arrow('a', 'Descendre'));
    await tester.pumpAndSettle();
    expect(_order(tester), ['b', 'a', 'c']);
    expect(_focusedLabel, 'move a 1');

    // Keyboard activation moves the same item again; at the bottom its ↓ disables, so focus goes to its ↑.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_order(tester), ['b', 'c', 'a']);
    expect(_focusedLabel, 'move a -1');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_order(tester), ['b', 'a', 'c']);
    expect(_focusedLabel, 'move a -1');
  });
}
