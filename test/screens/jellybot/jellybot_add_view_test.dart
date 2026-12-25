import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/jellybot_add_flow_provider.dart';
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/jellybot/widgets/jellybot_add_view.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/widgets/shared/filter_menu.dart';

import '../../regressions/support/harness.dart';

class _NoUser extends User {
  @override
  AccountModel? build() => null;
}

class _SignedIn extends User {
  @override
  AccountModel? build() => benchAccount('http://127.0.0.1:1');
}

/// Answers when the test says so.
class _Search extends JellybotAddSearch {
  static _Search? last;
  static int builds = 0;

  /// Null: the first answer comes at once.
  static Completer<AddSearchResponseDto?>? first;

  @override
  Future<AddSearchResponseDto?> build(String query, AddSearchTab tab) async {
    last = this;
    builds++;
    return first == null ? _answer(const [], awaited: 3) : await first!.future;
  }

  void answer(AddSearchResponseDto response) => state = AsyncData(response);
}

AddSearchResponseDto _answer(
  List<String> titles, {
  bool complete = false,
  int awaited = 0,
  int failed = 0,
  List<String>? silent,
  String? id = 'abc',
}) => AddSearchResponseDto(
  groups: [
    for (final t in titles)
      AddTitleDto(
        key: t,
        title: t,
        type: AddTitleType.movie,
        best: AddReleaseDto(releaseRef: 'r1.$t'),
      ),
  ],
  complete: complete,
  searchId: complete ? null : id,
  sitesAwaited: awaited,
  failedProviders: failed,
  failedSites: silent,
);

void main() {
  setUp(() {
    _Search.first = null;
    _Search.builds = 0;
  });

  Future<void> pump(
    WidgetTester tester, {
    bool tv = false,
    AddSearchTab tab = AddSearchTab.all,
    Map<String, Object> saved = const {},
  }) async {
    tester.view.physicalSize = tv ? const Size(1280, 720) : const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(saved);
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        // As in main.dart.
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          userProvider.overrideWith(tab == AddSearchTab.books ? _SignedIn.new : _NoUser.new),
          jellybotCanAddProvider.overrideWith((ref) async => true),
          jellybotKnowsBooksProvider.overrideWith((ref) async => true),
          jellybotAddSearchProvider.overrideWith2((_) => _Search()),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AdaptiveLayout(
            data: AdaptiveLayoutModel(
              viewSize: tv ? ViewSize.television : ViewSize.phone,
              layoutMode: tv ? LayoutMode.dual : LayoutMode.single,
              inputDevice: tv ? InputDevice.dPad : InputDevice.touch,
              platform: TargetPlatform.android,
              isDesktop: false,
              posterDefaults: const PosterDefaults(size: 350, ratio: 0.55),
              controller: const {},
              sideBarWidth: 0,
              topBarHeight: 0,
              statusBarHeight: 0,
            ),
            child: child!,
          ),
          home: Scaffold(
            body: JellybotAddView(initialQuery: 'dune', initialTab: tab, onViewMyAdds: () {}),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> answer(WidgetTester tester, AddSearchResponseDto response) async {
    _Search.last!.answer(response);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder card(String title) => find.byWidgetPredicate((w) => w is AddTitleCard && w.title.title == title);
  List<String> grid(WidgetTester tester) => tester
      .widgetList<AddTitleCard>(find.byType(AddTitleCard, skipOffstage: false))
      .map((c) => c.title.title!)
      .toList();
  final many = [for (var i = 0; i < 12; i++) 'film $i'];

  testWidgets('"Aucun titre" is only said at the end; until then, how many sites are awaited', (tester) async {
    await pump(tester);
    expect(find.text('Recherche sur 3 sites encore…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('Aucun titre'), findsNothing);
    await answer(tester, _answer([], complete: true));
    expect(find.textContaining('Aucun titre'), findsOneWidget);
    expect(find.textContaining('encore…'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('phone: nothing on screen or above it moves, the best title comes just below', (tester) async {
    await pump(tester);
    await answer(tester, _answer(many, awaited: 1));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    final onScreen = many
        .where(
          (t) =>
              card(t).hitTestable().evaluate().isNotEmpty ||
              (tester.any(card(t)) && tester.getRect(card(t)).overlaps(const Rect.fromLTWH(0, 0, 400, 800))),
        )
        .toList();
    final before = {for (final t in onScreen) t: tester.getTopLeft(card(t))};
    expect(before, isNotEmpty);

    await answer(tester, _answer(['le meilleur', ...many.reversed], complete: true, silent: ['Wawacity'], failed: 1));

    for (final MapEntry(:key, :value) in before.entries) {
      expect(tester.getTopLeft(card(key)), value, reason: key);
    }
    final order = grid(tester);
    final lastSeen = many.indexOf(onScreen.last);
    expect(order.take(lastSeen + 1), many.take(lastSeen + 1));
    expect(order[lastSeen + 1], 'le meilleur');
    expect(order.toSet(), {...many, 'le meilleur'});
  });

  testWidgets('TV: the focus stays on its button, and its card where it is', (tester) async {
    await pump(tester, tv: true);
    await answer(tester, _answer(many.take(3).toList(), awaited: 2));
    final button = find.descendant(of: card('film 1'), matching: find.byWidgetPredicate((w) => w is FilledButton));
    Focus.of(tester.element(find.descendant(of: button, matching: find.byType(Text)))).requestFocus();
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus;
    final place = tester.getTopLeft(card('film 1'));

    await answer(tester, _answer(['nouveau', 'film 2', 'film 1', 'film 0'], awaited: 1));
    await answer(tester, _answer(['encore un', 'nouveau', 'film 2', 'film 1', 'film 0'], complete: true));

    expect(FocusManager.instance.primaryFocus, same(focused));
    expect(tester.getTopLeft(card('film 1')), place);
    expect(grid(tester).take(3), ['film 0', 'film 1', 'film 2']);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    final next = FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<AddTitleCard>();
    expect(next?.title.title, 'film 2');
  });

  testWidgets('the end names the silent site to an admin, counts them for the others, and moves nothing', (
    tester,
  ) async {
    await pump(tester);
    await answer(tester, _answer(['a'], awaited: 1));
    final place = tester.getTopLeft(card('a'));
    for (final (response, text) in [
      (_answer(['a'], complete: true, failed: 1, silent: ['Wawacity']), "Wawacity n'a pas répondu"),
      (_answer(['a'], complete: true, failed: 2, silent: ['Wawacity', 'C411']), "Wawacity et C411 n'ont pas répondu"),
      (_answer(['a'], complete: true, failed: 1), "Une source n'a pas répondu : il peut manquer des titres."),
      (_answer(['a'], complete: true), ''),
    ]) {
      await answer(tester, response);
      expect(find.text(text), findsWidgets);
      expect(tester.getTopLeft(card('a')), place);
    }
  });

  testWidgets('a card that gets more to say keeps its button in place, and so does the card next to it', (
    tester,
  ) async {
    await pump(tester);
    AddSearchResponseDto books(int tomes, int chapters, {bool complete = false}) => AddSearchResponseDto(
      groups: [
        for (final t in ['One Piece', 'One Punch'])
          AddTitleDto(
            key: t,
            title: t,
            year: 1997,
            type: AddTitleType.book,
            book: AddBookDto(tomes: t == 'One Piece' ? tomes : 1, chapters: chapters, releaseRefs: const ['r1.a']),
          ),
      ],
      complete: complete,
      searchId: complete ? null : 'abc',
    );
    await answer(tester, books(1, 0));
    Finder button(String t) => find.descendant(of: card(t), matching: find.text('Ajouter'));
    final before = [
      for (final t in ['One Piece', 'One Punch']) tester.getTopLeft(button(t)),
    ];
    await answer(tester, books(26, 3, complete: true));
    expect([
      for (final t in ['One Piece', 'One Punch']) tester.getTopLeft(button(t)),
    ], before);
  });

  testWidgets('a card above that grows does not push what is on screen', (tester) async {
    await pump(tester);
    await answer(tester, _answer(many, awaited: 1));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    final seen = many.firstWhere((t) => tester.getTopLeft(card(t)).dy > 100);
    final place = tester.getTopLeft(card(seen));
    final grown = _answer(many, complete: true);
    // On the server after all, with a season to add: a second button.
    grown.groups![0] = const AddTitleDto(
      key: 'film 0',
      title: 'film 0',
      type: AddTitleType.series,
      onServer: true,
      jellyfinItemId: 'abc',
      seasons: [AddSeasonDto(season: 2, best: AddReleaseDto(releaseRef: 'r1.s2'))],
    );
    final height = tester.getSize(card('film 0')).height;
    await answer(tester, grown);
    expect(tester.getSize(card('film 0')).height, greaterThan(height));
    expect(tester.getTopLeft(card(seen)), place);
  });

  FocusNode? focused() => FocusManager.instance.primaryFocus;
  AddTitleCard? focusedCard() => focused()?.context?.findAncestorWidgetOfExactType<AddTitleCard>();
  void focusOn(WidgetTester tester, Finder text) => Focus.of(tester.element(text)).requestFocus();

  testWidgets('TV: the focus stays on the card when Ajouter becomes Regarder, or when a book has no button left', (
    tester,
  ) async {
    await pump(tester, tv: true);
    await answer(tester, _answer(['a', 'b'], awaited: 1));
    focusOn(tester, find.descendant(of: card('b'), matching: find.text('Ajouter')));
    await tester.pump();
    expect(focusedCard()?.title.title, 'b');

    final owned = _answer(['a', 'b'], awaited: 1);
    owned.groups![1] = owned.groups![1].copyWith(onServer: true, jellyfinItemId: 'x');
    await answer(tester, owned);
    expect(find.descendant(of: card('b'), matching: find.text('Ajouter')), findsNothing);
    expect(focusedCard()?.title.title, 'b');

    final book = _answer(['a', 'b'], complete: true);
    book.groups![1] = const AddTitleDto(
      key: 'b',
      title: 'b',
      type: AddTitleType.book,
      book: AddBookDto(tomes: 1, followed: true),
    );
    await answer(tester, book);
    expect(
      find.descendant(of: card('b'), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)),
      findsNothing,
    );
    expect(focusedCard()?.title.title ?? tester.widget<AddTitleCard>(card('b')).title.title, 'b');
    expect(focused()?.context?.findAncestorStateOfType<State<AddTitleCard>>()?.widget.title.title, 'b');
  });

  for (final failed in [false, true]) {
    testWidgets('TV: Réessayer says it is running, asks once, and leaves the focus on a card; failed: $failed', (
      tester,
    ) async {
      if (failed) {
        _Search.first = Completer();
      }
      await pump(tester, tv: true);
      if (failed) {
        _Search.first!.completeError(const JellybotAddSearchException(500));
        await tester.pump();
      } else {
        await answer(tester, _answer(['a', 'b'], id: null));
      }
      await tester.pump();
      await tester.ensureVisible(find.text('Réessayer'));
      _Search.first = Completer();
      final builds = _Search.builds;
      focusOn(tester, find.text('Réessayer'));
      await tester.pump();
      final button = focused();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(_Search.builds, builds + 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text("La recherche s'est arrêtée avant la fin."), findsNothing);
      expect(focused(), same(button));

      _Search.first!.complete(_answer(['a', 'b'], awaited: 2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Réessayer'), findsNothing);
      expect(focused()?.context?.widget, isNot(isA<FocusScope>()));
      expect(failed || focusedCard() != null, isTrue);
      expect(focused()?.hasPrimaryFocus, isTrue);
      expect(focused(), isNot(isA<FocusScopeNode>()));
    });
  }

  testWidgets('a search cut short with nothing found does not say there is nothing', (tester) async {
    await pump(tester);
    await answer(tester, _answer([], id: null));
    expect(find.textContaining('Aucun titre'), findsNothing);
    expect(find.text("La recherche s'est arrêtée avant la fin."), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('a search cut short keeps its titles and offers to try again', (tester) async {
    await pump(tester);
    await answer(tester, _answer(['a'], id: null));
    expect(find.text("La recherche s'est arrêtée avant la fin."), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
    expect(card('a'), findsOneWidget);
  });

  testWidgets('advanced search is there for every user who can add, not only admins', (tester) async {
    await pump(tester, tv: true, tab: AddSearchTab.books);
    final account = ProviderScope.containerOf(tester.element(find.byType(JellybotAddView))).read(userProvider);
    expect(account, isNotNull);
    expect(account?.policy?.isAdministrator ?? false, isFalse);
    expect(find.widgetWithText(FilterChip, 'Recherche avancée'), findsOneWidget);
  });

  group('books by language', () {
    AddSearchResponseDto books(Map<String, String?> languages, {bool complete = false, AddTitleType? type}) =>
        AddSearchResponseDto(
          groups: [
            for (final MapEntry(key: title, value: language) in languages.entries)
              AddTitleDto(
                key: title,
                title: title,
                type: type ?? AddTitleType.book,
                book: AddBookDto(tomes: 1, chapters: 0, language: language, releaseRefs: const ['r1.a']),
              ),
          ],
          complete: complete,
          searchId: complete ? null : 'abc',
          sitesAwaited: complete ? 0 : 1,
        );
    final filter = find.byType(FilterMenu<BookLanguage?>);

    Future<void> choose(WidgetTester tester, String option) async {
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.tap(find.text(option).last);
      await tester.pumpAndSettle();
    }

    const both = {'un': 'fr', 'one (EN)': 'en', 'deux': 'fr', 'sans langue': null};

    testWidgets('counts each language, and narrows what is there without another search', (tester) async {
      await pump(tester, tab: AddSearchTab.books);
      expect(filter, findsNothing);
      await answer(tester, books(both, complete: true));
      final builds = _Search.builds;
      expect(find.text('Langue : Toutes'), findsOneWidget);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      for (final option in ['Toutes · 4', 'Français · 2', 'Anglais · 1']) {
        expect(find.text(option), findsOneWidget);
      }
      await tester.tap(find.text('Français · 2'));
      await tester.pumpAndSettle();
      expect(grid(tester), ['un', 'deux']);
      expect(find.text('2 titres trouvés.'), findsOneWidget);
      await choose(tester, 'Toutes · 4');
      // The one without a language only shows here.
      expect(grid(tester), both.keys);
      expect(_Search.builds, builds);
    });

    testWidgets('results that come later follow the filter, and the focus stays', (tester) async {
      await pump(tester, tv: true, tab: AddSearchTab.books, saved: {'bookAddLanguage_server_user': 'fr'});
      await answer(tester, books({'one (EN)': 'en'}));
      // Chosen before, still 0: it stays, and the search goes on.
      expect(find.text('Langue : Français'), findsOneWidget);
      expect(grid(tester), isEmpty);
      expect(find.text("Aucun des livres trouvés n'est dans cette langue."), findsOneWidget);
      expect(find.text('Recherche sur 1 site encore…'), findsOneWidget);
      focusOn(tester, find.text('Langue : Français'));
      await tester.pump();
      final focus = focused();

      await answer(tester, books(both));
      expect(grid(tester), ['un', 'deux']);
      expect(focused(), same(focus));

      focusOn(tester, find.descendant(of: card('deux'), matching: find.text('Ajouter')));
      await tester.pump();
      final place = tester.getTopLeft(card('deux'));
      await answer(tester, books({'trois': 'fr', 'two (EN)': 'en', ...both}, complete: true));
      expect(grid(tester).toSet(), {'un', 'deux', 'trois'});
      expect(focusedCard()?.title.title, 'deux');
      expect(tester.getTopLeft(card('deux')), place);
    });

    testWidgets('all hidden: said as it is, and one button shows them all', (tester) async {
      await pump(tester, tv: true, tab: AddSearchTab.books, saved: {'bookAddLanguage_server_user': 'en'});
      await answer(tester, books({'un': 'fr', 'deux': 'fr'}, complete: true));
      expect(find.text("Aucun des livres trouvés n'est dans cette langue."), findsOneWidget);
      expect(find.textContaining('Aucun titre trouvé'), findsNothing);
      focusOn(tester, find.text('Afficher toutes les langues'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(grid(tester), ['un', 'deux']);
      expect(focusedCard()?.title.title, 'un');
      expect((await SharedPreferences.getInstance()).getString('bookAddLanguage_server_user'), isNull);
    });

    testWidgets('nothing found at all is the ordinary message, without a filter', (tester) async {
      await pump(tester, tab: AddSearchTab.books, saved: {'bookAddLanguage_server_user': 'en'});
      await answer(tester, books({}, complete: true));
      expect(find.textContaining('Aucun titre trouvé'), findsOneWidget);
      expect(filter, findsNothing);
    });

    testWidgets('the choice is kept after a restart', (tester) async {
      await pump(tester, tab: AddSearchTab.books);
      await answer(tester, books(both, complete: true));
      await choose(tester, 'Anglais · 1');
      final kept = (await SharedPreferences.getInstance()).getString('bookAddLanguage_server_user');
      expect(kept, 'en');
      await tester.pumpWidget(const SizedBox());
      await pump(tester, tab: AddSearchTab.books, saved: {'bookAddLanguage_server_user': kept!});
      await answer(tester, books(both, complete: true));
      expect(find.text('Langue : Anglais'), findsOneWidget);
      expect(grid(tester), ['one (EN)']);
    });

    testWidgets('an older JellyBot gives no language: no filter, and nothing is hidden', (tester) async {
      await pump(tester, tab: AddSearchTab.books, saved: {'bookAddLanguage_server_user': 'en'});
      await answer(tester, books({'un': null, 'deux': null}, complete: true));
      expect(filter, findsNothing);
      expect(grid(tester), ['un', 'deux']);
    });

    testWidgets('not on the "Tout" tab', (tester) async {
      await pump(tester);
      await answer(tester, books(both, complete: true));
      expect(filter, findsNothing);
      expect(grid(tester), both.keys);
    });

    testWidgets('with a remote: Up from the first book, and no press more from the tabs to the books', (tester) async {
      await pump(tester, tv: true, tab: AddSearchTab.books);
      await answer(tester, books(both, complete: true));
      focusOn(tester, find.descendant(of: card('un'), matching: find.text('Ajouter')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(focused()?.context?.findAncestorWidgetOfExactType<FilterMenu<BookLanguage?>>(), isNotNull);
      focusOn(tester, find.text('Livres'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      var presses = 1;
      while (focusedCard() == null && presses < 4) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        presses++;
      }
      expect(presses, lessThanOrEqualTo(2));
    });
  });
}
