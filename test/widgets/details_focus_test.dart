import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/widgets/navigation_scaffold/components/navigation_body.dart';
import 'package:fladder/widgets/shared/focus_row.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';

import '../regressions/support/dashboard_app.dart';

void main() {
  testWidgets('a film or series page: Down leaves the row of buttons and scrolls the page, Up comes back', (
    tester,
  ) async {
    final rail = FocusNode();
    final scroll = ScrollController();
    addTearDown(rail.dispose);
    addTearDown(scroll.dispose);
    Widget button(String name) => TextButton(onPressed: () {}, child: Text(name));
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      pageApp(
        PageInfo(
          'Details',
          builder: (_) => FocusTraversalGroup(
            policy: GlobalFallbackTraversalPolicy(fallbackNode: rail),
            child: PullToRefresh(
              refreshOnStart: false,
              onRefresh: () async {},
              child: (context) => Scaffold(
                body: FocusScope(
                  autofocus: true,
                  child: ListView(
                    controller: scroll,
                    children: [
                      const SizedBox(height: 400),
                      FocusRow(child: Row(children: [button('play'), button('favourite')])),
                      button('summary'),
                      const SizedBox(height: 200),
                      button('cast'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        preferences,
        inputDevice: InputDevice.dPad,
      ),
    );
    await tester.pumpAndSettle();
    bool isOn(String name) => Focus.of(tester.element(find.text(name))).hasPrimaryFocus;
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    Focus.of(tester.element(find.text('favourite'))).requestFocus();
    await tester.pumpAndSettle();
    expect(isOn('favourite'), isTrue);

    await press(LogicalKeyboardKey.arrowDown);
    expect(isOn('summary'), isTrue);

    await press(LogicalKeyboardKey.arrowDown);
    expect(isOn('cast'), isTrue);
    expect(scroll.offset, greaterThan(0));

    await press(LogicalKeyboardKey.arrowUp);
    expect(isOn('summary'), isTrue);
  });
}
