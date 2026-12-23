import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/screens/shared/media/components/media_play_button.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

void main() {
  testWidgets('focused, the button has a ring that stands out from its progress', (tester) async {
    Future<void> pump({required bool focused}) => tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ThemeData.dark(),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => _layout(child!),
          home: Center(
            child: MediaPlayButton(item: null, label: 'Reprendre', forceFocusOutline: focused, onPressed: (_) {}),
          ),
        ),
      ),
    );
    final ring = find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).border?.top.color == ThemeData.dark().colorScheme.onSurface,
    );
    // Built at the first focus only.
    double ringOpacity() => ring.evaluate().isEmpty
        ? 0
        : tester
              .widget<FadeTransition>(find.ancestor(of: ring, matching: find.byType(FadeTransition)).first)
              .opacity
              .value;
    await pump(focused: false);
    await tester.pumpAndSettle();
    expect(ringOpacity(), 0);
    await pump(focused: true);
    await tester.pumpAndSettle();
    expect(ringOpacity(), 1);
    await pump(focused: false);
    await tester.pumpAndSettle();
    expect(ringOpacity(), 0);
  });

  testWidgets("a book's label shows its page with a large font", (tester) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const label = 'Reprendre : Tome 12 · Page 143';
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => _layout(
            MediaQuery(
              // The test font is twice as wide as a real one, hence the wide screen.
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: Center(
              child: MediaPlayButton(item: null, label: label, onPressed: (_) {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final texts = tester.renderObjectList<RenderParagraph>(find.text(label)).toList();
    expect(texts, hasLength(2));
    for (final text in texts) {
      expect(text.didExceedMaxLines, isFalse);
      expect(text.size.height, greaterThan(50));
    }
    expect(texts.first.localToGlobal(Offset.zero), texts.last.localToGlobal(Offset.zero));
    expect(tester.takeException(), isNull);
  });
}

Widget _layout(Widget child) => AdaptiveLayout(
  data: const AdaptiveLayoutModel(
    viewSize: ViewSize.phone,
    layoutMode: LayoutMode.single,
    inputDevice: InputDevice.touch,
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
