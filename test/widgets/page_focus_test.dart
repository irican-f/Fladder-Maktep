import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/widgets/navigation_scaffold/components/navigation_body.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';

void main() {
  testWidgets('a page that opened with nothing to focus: an arrow of the remote leads to its button, and back', (
    tester,
  ) async {
    final rail = FocusNode();
    addTearDown(rail.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Row(
            children: [
              TextButton(focusNode: rail, onPressed: () {}, child: const Text('rail')),
              Expanded(
                child: FocusTraversalGroup(
                  policy: GlobalFallbackTraversalPolicy(fallbackNode: rail),
                  child: PullToRefresh(
                    refreshOnStart: false,
                    onRefresh: () async {},
                    child: (context) => ListView(
                      children: [
                        Center(
                          child: TextButton(onPressed: () {}, child: const Text('address')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    bool onButton() => Focus.of(tester.element(find.text('address'))).hasPrimaryFocus;
    expect(onButton(), isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(onButton(), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(rail.hasPrimaryFocus, isTrue);
  });
}
