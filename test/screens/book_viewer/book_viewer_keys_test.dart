import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/screens/book_viewer/book_viewer_keys.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

void main() {
  late BookViewController controller;
  late List<String> calls;

  Future<void> open(WidgetTester tester, BookReadingMode mode, {InputDevice device = InputDevice.dPad}) async {
    calls = [];
    controller = BookViewController();
    addTearDown(controller.dispose);
    controller.attach(
      controller,
      jumpToPage: (_) {},
      turn: (direction) => calls.add('turn $direction'),
      scroll: (direction) => calls.add('scroll $direction'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AdaptiveLayout(
          data: AdaptiveLayoutModel(
            viewSize: ViewSize.television,
            layoutMode: LayoutMode.single,
            inputDevice: device,
            platform: TargetPlatform.android,
            isDesktop: false,
            posterDefaults: const PosterDefaults(size: 300, ratio: 0.55),
            controller: const {},
            sideBarWidth: 0,
            topBarHeight: 0,
            statusBarHeight: 0,
          ),
          child: BookViewerKeys(
            viewController: controller,
            mode: mode,
            child: ListenableBuilder(
              listenable: controller.visibilityChanged,
              builder: (context, _) => HiddenControls(
                hidden: !controller.controlsVisible,
                focusNode: controller.controlsFocus,
                child: Row(
                  children: [
                    IconButton(onPressed: () => calls.add('first'), icon: const Icon(Icons.abc)),
                    IconButton(
                      focusNode: controller.settingsFocus,
                      onPressed: () => calls.add('settings'),
                      icon: const Icon(Icons.settings),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('remote: arrows read, OK reaches the controls, hiding them reads again', (tester) async {
    await open(tester, BookReadingMode.vertical);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(calls, ['scroll 1']);
    expect(controller.controlsVisible, isFalse);

    await press(tester, LogicalKeyboardKey.select);
    expect(controller.controlsVisible, isTrue);
    expect(controller.settingsFocus.hasFocus, isTrue);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.select);
    expect(calls, ['scroll 1', 'first']);

    controller.toggleControls(value: false);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(calls, ['scroll 1', 'first', 'scroll -1', 'turn 1']);
  });

  testWidgets('remote: OK reaches the controls that are already shown, without waiting for a frame', (tester) async {
    // As on a TV: a key does not change how the focus is shown, which would draw a frame.
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
    await open(tester, BookReadingMode.vertical);
    await tester.pumpAndSettle();
    expect(controller.controlsVisible, isTrue);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    // On a real device nothing else would draw one.
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(controller.settingsFocus.hasFocus, isTrue);
  });

  testWidgets('right to left swaps the arrows, not page down', (tester) async {
    await open(tester, BookReadingMode.rightToLeft, device: InputDevice.pointer);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.pageDown);
    expect(calls, ['turn 1', 'turn -1', 'turn 1']);
    // With a keyboard the controls stay as they are.
    expect(controller.controlsVisible, isTrue);
  });

  testWidgets('remote: the button of the error screen gets the focus and OK', (tester) async {
    final errorFocus = FocusNode();
    addTearDown(errorFocus.dispose);
    final behind = FocusNode();
    addTearDown(behind.dispose);
    final view = BookViewController();
    addTearDown(view.dispose);
    final pressed = <String>[];
    Widget page({required bool error}) => MaterialApp(
      home: AdaptiveLayout(
        data: const AdaptiveLayoutModel(
          viewSize: ViewSize.television,
          layoutMode: LayoutMode.single,
          inputDevice: InputDevice.dPad,
          platform: TargetPlatform.android,
          isDesktop: false,
          posterDefaults: PosterDefaults(size: 300, ratio: 0.55),
          controller: {},
          sideBarWidth: 0,
          topBarHeight: 0,
          statusBarHeight: 0,
        ),
        child: Column(
          children: [
            Focus(focusNode: behind, child: const SizedBox(width: 10, height: 10)),
            BookViewerKeys(
              viewController: view,
              mode: BookReadingMode.leftToRight,
              errorFocus: error ? errorFocus : null,
              child: error
                  ? TextButton(focusNode: errorFocus, onPressed: () => pressed.add('back'), child: const Text('back'))
                  : const Text('loading'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(page(error: false));
    await tester.pumpWidget(page(error: true));
    await tester.pumpAndSettle();
    expect(errorFocus.hasFocus, isTrue);
    await press(tester, LogicalKeyboardKey.select);
    expect(pressed, ['back']);

    // The page behind takes the focus: the reader takes it back, once.
    behind.requestFocus();
    await tester.pumpAndSettle();
    expect(errorFocus.hasFocus, isTrue);
  });
}
