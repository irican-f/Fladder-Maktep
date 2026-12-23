import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/util/focus_helper.dart';

void main() {
  testWidgets('the focused item is gone or out of sight: the first one on screen takes the focus', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    late BuildContext page;
    Future<void> pump(List<String> items) => tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            page = context;
            return ListView(
              controller: scroll,
              children: [
                for (final item in items)
                  SizedBox(
                    key: ValueKey(item),
                    height: 150,
                    child: TextButton(onPressed: () {}, child: Text(item)),
                  ),
              ],
            );
          },
        ),
      ),
    );
    bool isOn(String item) => FocusManager.instance.primaryFocus!.rect.overlaps(tester.getRect(find.text(item)));

    await pump(['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h']);
    Focus.of(tester.element(find.text('c'))).requestFocus();
    await tester.pump();
    focusSomethingVisible(page);
    await tester.pump();
    expect(isOn('c'), isTrue);

    await pump(['a', 'b', 'd', 'e', 'f', 'g', 'h']);
    await tester.pump();
    focusSomethingVisible(page);
    await tester.pump();
    expect(isOn('a'), isTrue);

    scroll.jumpTo(310);
    await tester.pump();
    focusSomethingVisible(page);
    await tester.pump();
    expect(isOn('e'), isTrue);
  });

  testWidgets('a remote without a device id leaves the highlight hidden, unless the strategy is set', (tester) async {
    // What adb and HDMI-CEC remotes send.
    Future<void> down() => tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/keyevent',
      const JSONMessageCodec().encodeMessage({
        'type': 'keydown',
        'keymap': 'android',
        'keyCode': 20,
        'plainCodePoint': 0,
        'codePoint': 0,
        'scanCode': 0,
        'metaState': 0,
        'flags': 0,
        'source': 257,
        'repeatCount': 0,
        'deviceId': -1,
      }),
      (_) {},
    );
    addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
    await down();
    expect(FocusManager.instance.highlightMode, FocusHighlightMode.touch);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    expect(FocusManager.instance.highlightMode, FocusHighlightMode.traditional);
    await tester.tapAt(Offset.zero);
    expect(FocusManager.instance.highlightMode, FocusHighlightMode.traditional);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
