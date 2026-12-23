import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/screens/shared/media/poster_row.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';

import 'support/dashboard_app.dart';
import 'support/harness.dart';

/// Rows are built as they come near the screen: a remote still reaches each of them, one press at a time.
void main() {
  setUpBench();

  testWidgets('a remote goes down through every row and back up', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(dashboardApp(preferences, inputDevice: InputDevice.dPad));
    await tester.pump(const Duration(seconds: 2));

    String? focusedRow() =>
        FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<PosterRow>()?.label;

    Future<List<String>> travel(LogicalKeyboardKey key, Duration pace) async {
      final seen = <String>[];
      for (var press = 0; press < 24; press++) {
        final row = focusedRow();
        if (row != null && (seen.isEmpty || seen.last != row)) seen.add(row);
        await tester.sendKeyEvent(key);
        await tester.pump(pace);
        await tester.pump(pace);
      }
      return seen;
    }

    // Slowly, then as fast as a held-down key.
    final down = await travel(LogicalKeyboardKey.arrowDown, const Duration(milliseconds: 400));
    printOnFailure('down: $down');
    expect(down.toSet(), hasLength(down.length), reason: 'no row twice');
    expect(down.length, greaterThanOrEqualTo(12));
    final up = await travel(LogicalKeyboardKey.arrowUp, const Duration(milliseconds: 25));
    printOnFailure('up: $up');
    expect(up, down.reversed);
    final fastDown = await travel(LogicalKeyboardKey.arrowDown, const Duration(milliseconds: 25));
    printOnFailure('fast down: $fastDown');
    expect(fastDown, down);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
