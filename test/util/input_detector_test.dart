import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/input_detector.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/widgets/shared/fladder_slider.dart';

/// A mouse or a finger used right after the arrows of a keyboard: the first click was lost.
void main() {
  late InputDevice device;

  /// As in the app: around everything, menus included.
  Future<void> open(WidgetTester tester, Widget page) => tester.pumpWidget(
    InputDetector(
      isDesktop: true,
      htpcMode: false,
      child: (input) {
        device = input;
        return AdaptiveLayout(
          data: AdaptiveLayoutModel(
            viewSize: ViewSize.desktop,
            layoutMode: LayoutMode.single,
            inputDevice: input,
            platform: TargetPlatform.windows,
            isDesktop: true,
            posterDefaults: const PosterDefaults(size: 300, ratio: 0.55),
            controller: const {},
            sideBarWidth: 0,
            topBarHeight: 0,
            statusBarHeight: 0,
          ),
          child: MaterialApp(home: Scaffold(body: page)),
        );
      },
    ),
  );

  Future<void> arrow(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(device, InputDevice.dPad);
  }

  for (final (kind, after) in [
    (PointerDeviceKind.mouse, InputDevice.pointer),
    (PointerDeviceKind.touch, InputDevice.touch),
  ]) {
    testWidgets('${kind.name}: every press counts once after an arrow, the first one too', (tester) async {
      var pressed = 0;
      await open(
        tester,
        Center(
          child: FilledButton(onPressed: () => pressed++, child: const Text('ok')),
        ),
      );
      for (var i = 1; i <= 3; i++) {
        await arrow(tester);
        await tester.tap(find.text('ok'), kind: kind);
        await tester.pumpAndSettle();
        expect((pressed, device), (i * 2 - 1, after));
        await tester.tap(find.text('ok'), kind: kind);
        await tester.pumpAndSettle();
        expect(pressed, i * 2);
      }
    });
  }

  testWidgets('a mouse that only moves changes nothing while the arrows are used', (tester) async {
    final hovered = <int>[];
    var moves = 0;
    await open(
      tester,
      Listener(
        onPointerHover: (_) => moves++,
        child: Column(
          children: [
            for (var i = 0; i < 3; i++)
              MouseRegion(
                onEnter: (_) => hovered.add(i),
                child: const SizedBox(width: 800, height: 100, child: ColoredBox(color: Colors.red)),
              ),
          ],
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(100, 50));
    addTearDown(mouse.removePointer);
    await tester.pump();
    expect(hovered, [0]);

    await arrow(tester);
    moves = 0;
    await mouse.moveTo(const Offset(100, 150));
    await tester.pumpAndSettle();
    // Nothing under it reacts, but for who asked to know.
    expect((hovered.toString(), moves, device), ('[0]', 1, InputDevice.dPad));
    await mouse.moveTo(const Offset(100, 150));
    expect(moves, 1);

    await mouse.down(const Offset(100, 250));
    await mouse.up();
    await tester.pumpAndSettle();
    await mouse.moveTo(const Offset(100, 150));
    await tester.pump();
    expect((hovered.toString(), device), ('[0, 2, 1]', InputDevice.pointer));
  });

  testWidgets('a slider, built otherwise for the arrows, is dragged to the end', (tester) async {
    final calls = <String>[];
    var value = 0.0;
    await open(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: const EdgeInsets.all(100),
          child: FladderSlider(
            value: value,
            max: 100,
            onChangeStart: (_) => calls.add('start'),
            onChanged: (to) => setState(() => value = to),
            onChangeEnd: (to) => calls.add('end ${to.round()}'),
          ),
        ),
      ),
    );
    await arrow(tester);
    final box = tester.getRect(find.byType(FladderSlider));
    final mouse = await tester.startGesture(box.centerLeft + const Offset(60, 0), kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 30; i++) {
      await mouse.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect((calls.toString(), value.round(), device), ('[start]', 60, InputDevice.dPad));
    await mouse.up();
    await tester.pumpAndSettle();
    expect((calls.toString(), device), ('[start, end 60]', InputDevice.pointer));

    // A click, then the keys again.
    await arrow(tester);
    await tester.tapAt(box.centerLeft + const Offset(150, 0), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect((calls.last, value.round(), device), ('end 25', 25, InputDevice.pointer));
    await arrow(tester);
    tester.state<FocusButtonState>(find.byType(FocusButton)).focusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect((calls.last, value.round(), device), ('end 30', 30, InputDevice.dPad));
  });

  testWidgets('the wheel and a trackpad scroll, the focus stays', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await open(
      tester,
      ListView(
        controller: scroll,
        children: [
          TextButton(focusNode: focus, onPressed: () {}, child: const Text('top')),
          const SizedBox(height: 5000),
        ],
      ),
    );
    await arrow(tester);
    focus.requestFocus();
    await tester.pump();
    final mouse = TestPointer(5, PointerDeviceKind.mouse)..hover(const Offset(300, 300));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 50)));
    await tester.pumpAndSettle();
    expect(scroll.offset, 50);
    final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await pad.panZoomStart(const Offset(300, 300));
    for (var i = 1; i <= 10; i++) {
      await pad.panZoomUpdate(const Offset(300, 300), pan: Offset(0, -10.0 * i));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await pad.panZoomEnd();
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(100));
    expect((focus.hasPrimaryFocus, device), (true, InputDevice.dPad));
  });

  testWidgets('a text field takes the focus and the keyboard; elsewhere, a click takes it away', (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    final field = FocusNode(), button = FocusNode();
    addTearDown(field.dispose);
    addTearDown(button.dispose);
    await open(
      tester,
      Column(
        children: [
          TextButton(focusNode: button, onPressed: () {}, child: const Text('button')),
          TextField(controller: text, focusNode: field),
        ],
      ),
    );
    await arrow(tester);
    button.requestFocus();
    await tester.pump();
    await tester.tap(find.byType(TextField), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect((field.hasPrimaryFocus, tester.testTextInput.isVisible), (true, true));
    tester.testTextInput.enterText('abc');
    await tester.pump();
    expect(text.text, 'abc');

    // The same when it is a drag that selects.
    button.requestFocus();
    await tester.pumpAndSettle();
    await arrow(tester);
    final mouse = await tester.startGesture(tester.getCenter(find.byType(TextField)), kind: PointerDeviceKind.mouse);
    await mouse.moveBy(const Offset(-300, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await mouse.moveBy(const Offset(-300, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(field.hasPrimaryFocus, isTrue);

    button.requestFocus();
    await tester.pumpAndSettle();
    await arrow(tester);
    button.requestFocus();
    await tester.pump();
    await tester.tapAt(const Offset(400, 500), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(button.hasPrimaryFocus, isFalse);
  });

  testWidgets('an open menu answers to the click, and a click outside closes it', (tester) async {
    final chosen = <int>[];
    final menu = MenuController();
    await open(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: MenuAnchor(
          controller: menu,
          menuChildren: [
            for (var i = 0; i < 3; i++) MenuItemButton(onPressed: () => chosen.add(i), child: Text('item $i')),
          ],
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    menu.open();
    await tester.pumpAndSettle();
    await arrow(tester);
    await tester.tap(find.text('item 1'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect((chosen.toString(), menu.isOpen), ('[1]', false));

    menu.open();
    await tester.pumpAndSettle();
    await arrow(tester);
    await tester.tapAt(const Offset(600, 500), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect((chosen.toString(), menu.isOpen), ('[1]', false));
  });

  testWidgets('a press that is cancelled presses nothing, the next one counts', (tester) async {
    var pressed = 0;
    await open(
      tester,
      Center(
        child: FilledButton(onPressed: () => pressed++, child: const Text('ok')),
      ),
    );
    await arrow(tester);
    final finger = await tester.startGesture(tester.getCenter(find.text('ok')));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect((pressed, device), (0, InputDevice.touch));
    await tester.tap(find.text('ok'));
    expect(pressed, 1);
  });

  testWidgets('two fingers, a double tap and a long press work at once', (tester) async {
    final calls = <String>[];
    await open(
      tester,
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: () => calls.add('double'),
        onLongPress: () => calls.add('long'),
        onScaleEnd: (_) => calls.add('scale'),
        child: const SizedBox.expand(),
      ),
    );
    await arrow(tester);
    await tester.tapAt(const Offset(300, 300));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(const Offset(300, 300));
    await tester.pumpAndSettle();
    expect(calls, ['double']);
    await arrow(tester);
    await tester.longPressAt(const Offset(300, 300));
    await tester.pumpAndSettle();
    expect(calls, ['double', 'long']);
    await arrow(tester);
    final a = await tester.startGesture(const Offset(300, 300)), b = await tester.startGesture(const Offset(400, 300));
    for (var i = 0; i < 10; i++) {
      await a.moveBy(const Offset(-10, 0));
      await b.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await tester.pump();
    await b.up();
    await tester.pumpAndSettle();
    expect((calls.contains('scale'), device), (true, InputDevice.touch));
  });

  testWidgets('moved and scaled, the click still lands where it is', (tester) async {
    final at = <Offset>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Transform.translate(
          offset: const Offset(50, 20),
          child: Transform.scale(
            scale: 0.5,
            alignment: Alignment.topLeft,
            child: InputDetector(
              isDesktop: true,
              htpcMode: false,
              child: (input) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => at.add(details.localPosition),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(150, 120), kind: PointerDeviceKind.mouse);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.tapAt(const Offset(150, 120), kind: PointerDeviceKind.mouse);
    expect(at, const [Offset(200, 200), Offset(200, 200)]);
  });
}
