import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

final _book = BookModel(
  parentName: null,
  path: '/books/S/S T01.cbz',
  name: 'S T01',
  id: '1',
  overview: const OverviewModel(),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: 0,
  primaryRatio: null,
  userData: const UserData(),
  canDownload: true,
  canDelete: false,
);

class _Viewer extends BookViewerNotifier {
  _Viewer(super.ref, BookDownload? download) {
    state = BookViewerModel(book: _book, loading: true, download: download);
  }
}

void main() {
  Future<void> pump(WidgetTester tester, {BookDownload? download, bool open = true}) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = BookViewController();
    await tester.pumpWidget(
      ProviderScope(
        key: ValueKey(download),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          bookViewerProvider.overrideWith((ref) => _Viewer(ref, download)),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AdaptiveLayout(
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
            child: child!,
          ),
          home: open
              ? Scaffold(
                  body: BookViewerControls(
                    provider: bookDetailsProvider('S'),
                    viewController: controller,
                    onOpenBook: (_) {},
                  ),
                )
              : const SizedBox(),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('light status bar icons on the black reader, the icons of the app once it closes', (tester) async {
    for (final (theme, icons) in [(Brightness.light, Brightness.dark), (Brightness.dark, Brightness.light)]) {
      tester.platformDispatcher.platformBrightnessTestValue = theme;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pump(tester);
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
      await pump(tester, open: false);
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, icons, reason: '$theme');
    }
  });

  testWidgets('a big book: size and percentage; only the size when the total is unknown', (tester) async {
    await pump(tester, download: (received: 84 << 20, total: 285 << 20));
    // The space before the sign is one that doesn't break.
    expect(find.textContaining(RegExp(r'^84 Mo sur 285 Mo · 29\s%$')), findsOneWidget);
    expect(tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator)).value, closeTo(0.29, 0.01));
    await pump(tester, download: (received: 84 << 20, total: null));
    expect(find.text('84 Mo'), findsOneWidget);
    await pump(tester);
    expect(find.textContaining('Mo'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
