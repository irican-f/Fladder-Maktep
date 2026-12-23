import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/folder_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/screens/shared/media/components/poster_image.dart';
import 'package:fladder/screens/shared/media/poster_row.dart';
import 'package:fladder/screens/shared/media/poster_widget.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/books/book_tiles.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

BookModel _book(String id) => BookModel(
  name: id,
  id: id,
  parentName: 'Livres',
  overview: const OverviewModel(),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: const UserData(),
  canDownload: false,
  canDelete: false,
);

FolderModel _folder(String id) => FolderModel(
  name: id,
  id: id,
  items: const [],
  overview: const OverviewModel(),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: const UserData(),
);

ItemBaseModel _other(String id) => ItemBaseModel(
  name: id,
  id: id,
  overview: const OverviewModel(),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: const UserData(),
  canDownload: false,
  canDelete: false,
  jellyType: null,
);

void main() {
  test('only books and series folders make a book list', () {
    expect(isBookList([_folder('a'), _folder('b'), _book('c')]), isTrue);
    expect(isBookList([_book('c'), _other('film')]), isFalse);
    // Folders say nothing of what they hold, except in a books library.
    expect(isBookList([_folder('a')]), isFalse);
    expect(isBookList([_folder('a')], inBooksLibrary: true), isTrue);
    expect(isBookList([_folder('a'), _other('film')], inBooksLibrary: true), isFalse);
    expect(isBookList([], inBooksLibrary: true), isFalse);
  });

  Future<void> pump(WidgetTester tester, Widget Function(BuildContext) builder, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: AdaptiveLayout(
              data: const AdaptiveLayoutModel(
                viewSize: ViewSize.desktop,
                layoutMode: LayoutMode.dual,
                inputDevice: InputDevice.touch,
                platform: TargetPlatform.android,
                isDesktop: false,
                posterDefaults: PosterDefaults(size: 350, ratio: 0.55),
                controller: {},
                sideBarWidth: 0,
                topBarHeight: 0,
                statusBarHeight: 0,
              ),
              child: child!,
            ),
          ),
          home: Scaffold(body: Builder(builder: builder)),
        ),
      ),
    );
    await tester.pump();
  }

  double coverRatio(WidgetTester tester) => tester.getSize(find.byType(PosterImage).first).aspectRatio;

  for (final columns in [2, 6]) {
    for (final textScale in [1.0, 1.5]) {
      testWidgets('grid: a 2:3 cover with $columns columns, text x$textScale', (tester) async {
        await pump(
          tester,
          (context) => GridView(
            gridDelegate: BookGridDelegate(
              crossAxisCount: columns,
              spacing: 8,
              textHeight: posterTextHeight(context, 2),
            ),
            children: [
              PosterWidget(poster: _book('a'), maxLines: 2),
              PosterWidget(poster: _folder('b'), maxLines: 2),
            ],
          ),
          textScale: textScale,
        );
        expect(tester.takeException(), isNull);
        expect(coverRatio(tester), closeTo(bookCoverRatio, 0.02));
      });
    }
  }

  testWidgets('row: a 2:3 cover for books, unchanged for a mixed row', (tester) async {
    await pump(tester, (context) => PosterRow(label: 'Livres', posters: [_folder('a'), _folder('b'), _book('c')]));
    expect(coverRatio(tester), closeTo(bookCoverRatio, 0.02));
    await pump(tester, (context) => PosterRow(label: 'Tout', posters: [_folder('a'), _folder('b'), _other('film')]));
    expect(tester.widget<PosterWidget>(find.byType(PosterWidget).first).aspectRatio, 0.8);
  });
}
