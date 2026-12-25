import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:chopper/chopper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';
import 'package:fladder/providers/jellybot_add_flow_provider.dart';
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/jellybot/widgets/add_flow_sheet.dart';
import 'package:fladder/screens/jellybot/widgets/add_title_poster.dart';
import 'package:fladder/screens/jellybot/widgets/addition_status.dart';
import 'package:fladder/screens/jellybot/widgets/book_language_badge.dart';
import 'package:fladder/screens/jellybot/widgets/book_sites_dialog.dart';
import 'package:fladder/screens/jellybot/widgets/jellybot_add_view.dart';
import 'package:fladder/screens/jellybot/widgets/scroll_hint_row.dart';
import 'package:fladder/shaders/fade_edges.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

class _NoUser extends User {
  @override
  AccountModel? build() => null;
}

class _FakeActions extends JellybotBookActions {
  /// Holds the answer of an add until completed.
  Completer<void>? gate;
  final stopped = <String>[];
  final added = <String>[];
  final addedTitles = <String?>[];

  @override
  Future<Response<AddBookResultDto>> add(AddTitleDto group, List<String> releaseRefs) async {
    added.addAll(releaseRefs);
    addedTitles.add(group.title);
    await gate?.future;
    final result = AddBookResultDto(
      added: 1,
      sites: [AddBookSiteDto(releaseRef: releaseRefs.first, crawlLinkId: 'new-link')],
    );
    return Response(http.Response('', 200), result);
  }

  @override
  Future<bool> stop(String crawlLinkId) async {
    stopped.add(crawlLinkId);
    return true;
  }
}

AddTitleDto _book({bool novel = false, int tomes = 12, int chapters = 3, int onServer = 0, bool followed = false}) =>
    AddTitleDto(
      title: 'One Piece',
      year: 1997,
      type: AddTitleType.book,
      onServer: onServer > 0,
      jellyfinItemId: onServer > 0 ? 'abc' : null,
      book: AddBookDto(
        novel: novel,
        tomes: tomes,
        chapters: chapters,
        tomesOnServer: onServer,
        followed: followed,
        releaseRefs: const ['r1.a'],
      ),
      versions: const [
        AddReleaseDto(releaseRef: 'r1.a', providerName: 'Wawacity', title: 'One Piece T12', followedLinkId: 'link'),
        AddReleaseDto(releaseRef: 'r1.b', providerName: 'Tirexo', title: 'One Piece'),
      ],
    );

void main() {
  late _FakeActions actions;

  Future<void> pump(WidgetTester tester, Widget child, {Size size = const Size(360, 740)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    actions = _FakeActions();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [userProvider.overrideWith(_NoUser.new), jellybotBookActionsProvider.overrideWith(() => actions)],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AdaptiveLayout(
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
          home: Scaffold(body: child is BookSitesDialog ? child : SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pump();
  }

  Widget card(AddTitleDto title, {bool isAdmin = false}) => SizedBox(
    width: 160,
    child: AddTitleCard(title: title, isAdmin: isAdmin, onAdd: () {}, onWatch: () {}, onOtherVersions: () {}),
  );

  testWidgets('card: counts, what the server has, Lire', (tester) async {
    await pump(tester, card(_book(onServer: 3)));
    expect(find.text('Livre · 1997 · 12 tomes et 3 chapitres'), findsOneWidget);
    expect(find.text('3 tomes sur le serveur'), findsOneWidget);
    expect(find.text('Lire'), findsOneWidget);
    expect(find.text('Regarder'), findsNothing);
    expect(find.text('Ajouter'), findsOneWidget);
    expect(find.text('Déjà disponible'), findsNothing);
  });

  AddTitleDto solo(String title, String? language, {bool followed = false}) => AddTitleDto(
    title: title,
    year: 2018,
    type: AddTitleType.book,
    book: AddBookDto(tomes: 0, chapters: 200, language: language, followed: followed, releaseRefs: const ['r1.a']),
  );

  testWidgets('card: the language on the cover, French too, and once', (tester) async {
    for (final (title, language, label) in [
      ('SOLO LEVELING', 'fr', 'Français'),
      ('Solo Leveling (EN)', 'en', 'Anglais'),
    ]) {
      await pump(tester, card(solo(title, language)));
      expect(find.descendant(of: find.byType(AddTitlePoster), matching: find.text(label)), findsOneWidget);
      expect(find.textContaining(label), findsOneWidget);
      expect(find.text('Livre · 2018 · 200 chapitres'), findsOneWidget);
      // On the cover, which has no image, and under it.
      expect(find.text(BookLanguage.withoutMark(title)), findsNWidgets(2));
      expect(find.textContaining('(EN)'), findsNothing);
    }
  });

  testWidgets('card: no language, or one the app does not know: nothing is guessed', (tester) async {
    for (final language in [null, '', 'xx']) {
      await pump(tester, card(solo('Solo Leveling (EN)', language)));
      expect(find.byType(BookLanguageBadge), findsNothing, reason: '$language');
      expect(find.text('Solo Leveling (EN)'), findsNWidgets(2), reason: '$language');
    }
    await pump(tester, card(const AddTitleDto(title: 'Dune', year: 2021, type: AddTitleType.movie)));
    expect(find.byType(BookLanguageBadge), findsNothing);
  });

  testWidgets('card: on a narrow cover the language touches neither the other badge nor the title', (tester) async {
    await pump(tester, card(solo('Solo Leveling Ragnarok Side Stories (EN)', 'en', followed: true)));
    final language = tester.getRect(find.byType(BookLanguageBadge));
    final cover = tester.getRect(find.byType(AddTitlePoster));
    expect(cover.contains(language.topLeft) && cover.contains(language.bottomRight), isTrue);
    expect(language.overlaps(tester.getRect(find.text('Déjà suivi'))), isFalse);
    final title = find.descendant(of: find.byType(AddTitlePoster), matching: find.textContaining('Ragnarok'));
    expect(language.overlaps(tester.getRect(title)), isFalse);
  });

  test('chapters not counted, when every site only lists chapters', () {
    AddTitleDto on(List<String> sites) =>
        AddTitleDto(versions: [for (final site in sites) AddReleaseDto(providerId: site)]);
    final providers = [
      const IProvider(
        id: 'kiss',
        offers: {
          'bookListings': ['Chapters'],
        },
      ),
      const IProvider(
        id: 'wawa',
        offers: {
          'bookListings': ['Tomes', 'Chapters', 'Packs'],
        },
      ),
      const IProvider(id: 'old'),
    ];
    expect(listsOnlyChapters(on(['kiss']), providers), isTrue);
    expect(listsOnlyChapters(on(['kiss', 'wawa']), providers), isFalse);
    expect(listsOnlyChapters(on(['old']), providers), isFalse);
    expect(listsOnlyChapters(on(['gone']), providers), isFalse);
    expect(listsOnlyChapters(const AddTitleDto(), providers), isFalse);
  });

  testWidgets('card: the badge of a book', (tester) async {
    await pump(tester, card(_book(tomes: 3, chapters: 0, onServer: 3)));
    expect(find.text('Déjà disponible'), findsOneWidget);
    await pump(tester, card(_book(onServer: 3, followed: true)));
    expect(find.text('Déjà suivi'), findsOneWidget);
    expect(find.text('Déjà disponible'), findsNothing);
    expect(find.text('3 tomes sur le serveur'), findsOneWidget);
  });

  testWidgets('card: a novel without a number, already followed, still takes the remote', (tester) async {
    await pump(tester, card(_book(novel: true, tomes: 0, chapters: 0, followed: true)));
    expect(find.text('Roman · 1997'), findsOneWidget);
    expect(find.text('Déjà suivi'), findsOneWidget);
    expect(find.text('Ajouter'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(find.descendant(of: find.byType(AddTitleCard), matching: find.byType(Focus)), findsWidgets);
    expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<AddTitleCard>(), isNotNull);
  });

  testWidgets('card: a film without a button takes no stop, as before', (tester) async {
    const film = AddTitleDto(title: 'Big Film', year: 2001, type: AddTitleType.movie, onServer: true);
    await pump(tester, card(film));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<AddTitleCard>(), isNull);
  });

  testWidgets('tabs: faded on the side where more is hidden', (tester) async {
    Widget row(double width) => Center(
      child: SizedBox(
        width: 300,
        height: 50,
        child: ScrollHintRow(
          children: [
            SizedBox(width: width / 2),
            SizedBox(width: width / 2),
          ],
        ),
      ),
    );
    (double, double) fades() {
      final edges = tester.widget<FadeEdges>(find.byType(FadeEdges));
      return (edges.leftFade, edges.rightFade);
    }

    await pump(tester, row(280));
    await tester.pump();
    expect(fades(), (0, 0));
    await pump(tester, row(500));
    await tester.pump();
    expect(fades().$1, 0);
    expect(fades().$2, greaterThan(0));
    await tester.drag(find.byType(ScrollHintRow), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(fades().$1, greaterThan(0));
    expect(fades().$2, 0);
  });

  group('sheet', () {
    Future<void> show(WidgetTester tester, JellybotAddFlowState state) async {
      await pump(tester, const AddFlowSheet());
      final container = ProviderScope.containerOf(tester.element(find.byType(AddFlowSheet)));
      container.read(jellybotAddFlowProvider.notifier).debugSetState(state);
      // The progress indicator never settles.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    JellybotAddFlowState flow(AddFlowStep step, {AddBookResultDto? result, AddFlowFailure? failure, AddTitleDto? of}) =>
        JellybotAddFlowState(
          item: const ProviderSearchItemDto(title: 'One Piece'),
          category: MediaCategory.book,
          group: of ?? _book(onServer: 3),
          mediaTitle: 'One Piece',
          step: step,
          bookResult: result,
          failure: failure,
        );

    testWidgets('confirm says what will come, without a season', (tester) async {
      await show(tester, flow(AddFlowStep.confirming));
      expect(find.text('Livre · 1997 · 12 tomes et 3 chapitres'), findsOneWidget);
      expect(find.text('3 tomes sur le serveur'), findsOneWidget);
      expect(find.text('Les suivants arriveront tout seuls.'), findsOneWidget);
      expect(find.textContaining('prêt à lire'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
    });

    testWidgets('confirm and success name the language; the title sent keeps its mark', (tester) async {
      for (final (title, language, label) in [
        ('Solo Leveling', 'fr', 'Français'),
        ('Solo Leveling (EN)', 'en', 'Anglais'),
      ]) {
        final group = solo(title, language);
        for (final step in [AddFlowStep.confirming, AddFlowStep.committing, AddFlowStep.success]) {
          await show(tester, flow(step, of: group).copyWith(mediaTitle: title));
          expect(find.text(label), findsOneWidget, reason: '$step');
          expect(find.textContaining('(EN)'), findsNothing, reason: '$step');
        }
        await show(tester, flow(AddFlowStep.confirming, of: group).copyWith(mediaTitle: title));
        expect(find.textContaining(RegExp(r'^Ajouter «\sSolo Leveling\s»\s\?$')), findsOneWidget);
        final container = ProviderScope.containerOf(tester.element(find.byType(AddFlowSheet)));
        expect(container.read(jellybotAddFlowProvider)?.group?.title, title);
        final add = find.widgetWithText(FilledButton, 'Ajouter');
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pump();
        final sent = container.read(jellybotBookActionsProvider.notifier) as _FakeActions;
        expect(sent.addedTitles.last, title);
      }
      await show(tester, flow(AddFlowStep.confirming, of: solo('Solo Leveling (EN)', null)));
      expect(find.byType(BookLanguageBadge), findsNothing);
    });

    testWidgets('packs: a long download, and no count for one that hides its contents', (tester) async {
      AddTitleDto pack({int tomes = 12, bool unknown = false, bool fromPacks = false}) => AddTitleDto(
        title: 'One Piece',
        year: 1997,
        type: AddTitleType.book,
        book: AddBookDto(tomes: tomes, chapters: 0, fromPacks: fromPacks, unknownContent: unknown),
      );
      await show(tester, flow(AddFlowStep.confirming, of: pack(fromPacks: true)));
      expect(find.text('Livre · 1997 · 12 tomes'), findsOneWidget);
      expect(find.textContaining('Fourni en lot'), findsOneWidget);
      expect(find.textContaining('pas encore connu'), findsNothing);
      for (final tomes in [0, 3]) {
        await show(tester, flow(AddFlowStep.confirming, of: pack(tomes: tomes, unknown: true)));
        expect(find.text('Livre · 1997'), findsOneWidget, reason: '$tomes');
        expect(find.textContaining('pas encore connu'), findsOneWidget);
        expect(find.textContaining('Fourni en lot'), findsNothing);
      }
    });

    testWidgets('a one-shot promises no next one', (tester) async {
      await show(tester, flow(AddFlowStep.confirming, of: _book(tomes: 0, chapters: 0)));
      expect(find.text('Livre · 1997'), findsOneWidget);
      expect(find.text('Les suivants arriveront tout seuls.'), findsNothing);
    });

    testWidgets("an admin's page that belongs to another series says so", (tester) async {
      JellybotAddFlowState page(String? joins) => JellybotAddFlowState(
        item: const ProviderSearchItemDto(title: 'Overlord (Roman) T14'),
        category: MediaCategory.book,
        mediaTitle: 'Overlord',
        step: AddFlowStep.confirming,
        joinsSeries: joins,
      );
      await show(tester, page('Overlord'));
      expect(find.textContaining('rejoint la série'), findsOneWidget);
      await show(tester, page(null));
      expect(find.textContaining('rejoint la série'), findsNothing);
    });

    testWidgets('the start of the download is not promised at once', (tester) async {
      await show(tester, flow(AddFlowStep.confirming));
      expect(find.textContaining('démarre dans quelques minutes'), findsOneWidget);
      const waiting = AdditionDto(type: AddTitleType.book, state: AdditionState.waiting);
      final text = additionStatusText(tester.element(find.byType(AddFlowSheet)), waiting);
      expect(text, 'En attente, démarre dans quelques minutes');
    });

    testWidgets('progress fits a phone', (tester) async {
      await show(tester, flow(AddFlowStep.committing));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('30 secondes'), findsOneWidget);
      expect(find.byIcon(IconsaxPlusLinear.book_1), findsOneWidget);
      expect(find.byIcon(IconsaxPlusLinear.video_play), findsNothing);
    });

    testWidgets('partial success', (tester) async {
      await show(tester, flow(AddFlowStep.success, result: const AddBookResultDto(added: 1, failed: 1)));
      expect(find.text("C'est ajouté !"), findsOneWidget);
      expect(find.text("Un site n'a pas pu être ajouté."), findsOneWidget);
    });

    testWidgets('nothing new: the others were followed', (tester) async {
      const result = AddBookResultDto(added: 0, alreadyFollowed: 1, failed: 1);
      await show(tester, flow(AddFlowStep.success, result: result));
      expect(find.text("C'est ajouté !"), findsNothing);
      expect(find.text('Déjà suivi'), findsOneWidget);
      expect(find.text("Un site n'a pas pu être ajouté."), findsOneWidget);
    });

    testWidgets('time-out points to Mes ajouts', (tester) async {
      await show(tester, flow(AddFlowStep.failure, failure: AddFlowFailure.timedOut));
      expect(find.textContaining('Mes ajouts'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
    });
  });

  testWidgets('admin: stop one site, add another, with the remote', (tester) async {
    var changed = false;
    await pump(
      tester,
      BookSitesDialog(group: _book(), onChanged: () => changed = true),
      size: const Size(960, 540),
    );
    expect(find.text('Arrêter'), findsOneWidget);
    expect(find.text('Ajouter'), findsOneWidget);
    // The first button has the focus.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump();
    expect(actions.stopped, ['link']);
    expect(changed, isTrue);
    expect(find.text('Arrêter'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump();
    expect(actions.added, ['r1.b']);
    expect(find.text('Arrêter'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('closing the sites while one is added: the change and the message still come', (tester) async {
    var changes = 0;
    late BuildContext page;
    await pump(
      tester,
      Builder(
        builder: (context) {
          page = context;
          FladderSnack.setContext(context);
          return const SizedBox();
        },
      ),
      size: const Size(960, 540),
    );
    showBookSitesDialog(page, _book(), () => changes++);
    await tester.pumpAndSettle();
    final gate = actions.gate = Completer<void>();
    await tester.tap(find.text('Ajouter'));
    await tester.pump();
    Navigator.of(page).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BookSitesDialog), findsNothing);
    expect(changes, 0);
    gate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(changes, 1);
    expect(find.text(AppLocalizations.of(page).bookSiteAdded), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('Mes ajouts: tomes and chapters, nothing for an unknown count', (tester) async {
    const addition = AdditionDto(type: AddTitleType.book, state: AdditionState.ready, tomesReady: 3, chaptersReady: 2);
    late BuildContext context;
    await pump(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    String meta(AdditionDto a) => additionMeta(context, a, showingAll: false, now: DateTime(2026));
    expect(meta(addition), 'Livre · 3 tomes · 2 chapitres');
    expect(meta(const AdditionDto(type: AddTitleType.book, chaptersReady: 1)), 'Livre · 1 chapitre');
    expect(meta(const AdditionDto(type: AddTitleType.book)), 'Livre');
    expect(additionStatusText(context, addition), 'Prêt à lire');
    const arrived = AdditionDto(type: AddTitleType.book, state: AdditionState.downloading, arrived: true);
    expect(additionStatusText(context, arrived), 'Arrivé, bientôt visible');
    const downloading = AdditionDto(type: AddTitleType.book, state: AdditionState.downloading);
    expect(additionStatusText(context, downloading), 'Téléchargement en cours');
    expect(additionProgressValue(downloading), isNull);
  });
}
