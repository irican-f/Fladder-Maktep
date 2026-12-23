import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/screens/details_screens/components/book_series_list.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/books/reading_progress.dart';
import 'package:fladder/util/poster_defaults.dart';

BookModel _book(String unit, {bool read = false, String? chapters}) => BookModel(
  name: unit,
  id: unit,
  path: '/data/books/Toon/Toon $unit.cbz',
  parentName: null,
  overview: OverviewModel(tags: [if (chapters != null) 'chapters:$chapters']),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: UserData(played: read),
  canDownload: false,
  canDelete: false,
);

void main() {
  final listKey = GlobalKey<BookSeriesListState>();
  final opened = <String>[];

  Future<void> pump(WidgetTester tester, List<BookModel> books, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    opened.clear();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: AdaptiveLayout(
              data: const AdaptiveLayoutModel(
                viewSize: ViewSize.television,
                layoutMode: LayoutMode.dual,
                inputDevice: InputDevice.dPad,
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
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                SliverList.list(
                  children: [
                    const SizedBox(height: 300),
                    BookSeriesList(
                      key: listKey,
                      progress: ReadingProgress(books),
                      onOpen: (_, book) => opened.add(book.name),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<BookModel> chapters({int read = 0}) => [
    for (var i = 1; i <= 1000; i++) _book('Ch ${'$i'.padLeft(4, '0')}', read: i <= read),
  ];

  testWidgets('a thousand chapters: only the rows near the screen are built, also after a jump', (tester) async {
    await pump(tester, chapters());
    expect(find.text('Chapitre 1'), findsOneWidget);
    expect(find.byType(BookRow).evaluate().length, lessThan(40));

    final position = Scrollable.of(listKey.currentContext!).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('Chapitre 1000'), findsOneWidget);
    expect(find.text('Chapitre 1'), findsNothing);
    expect(find.byType(BookRow).evaluate().length, lessThan(40));
  });

  testWidgets('goes to a far chapter and gives it to the remote', (tester) async {
    await pump(tester, chapters(read: 700));
    listKey.currentState!.showChapters();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Chapitre 701')).top, inInclusiveRange(0, 800));
    final focused = FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<BookRow>();
    expect(focused?.book.name, 'Ch 0701');
    expect(find.byType(BookRow).evaluate().length, lessThan(40));
  });

  testWidgets('a folded chapter can be shown too', (tester) async {
    final books = [_book('T01', chapters: '1-3'), _book('Ch 0002'), _book('Ch 0004')];
    await pump(tester, books);
    expect(find.text('Chapitre 2'), findsNothing);
    listKey.currentState!.show(books[1]);
    await tester.pumpAndSettle();
    expect(find.text('Chapitre 2'), findsOneWidget);
  });

  testWidgets('rows hold their text at a large text size', (tester) async {
    await pump(tester, [
      _book('T01', chapters: '1-3'),
      _book('T02'),
      _book('Un très long titre de roman ' * 4),
    ], textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap opens the book', (tester) async {
    await pump(tester, [_book('T01'), _book('T02')]);
    await tester.tap(find.byType(BookRow).at(1));
    expect(opened, ['T02']);
  });
}
