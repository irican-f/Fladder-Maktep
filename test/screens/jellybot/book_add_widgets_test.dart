import 'package:material_ui/material_ui.dart';

import 'package:chopper/chopper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';
import 'package:fladder/providers/jellybot_add_flow_provider.dart';
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/jellybot/widgets/add_flow_sheet.dart';
import 'package:fladder/screens/jellybot/widgets/addition_status.dart';
import 'package:fladder/screens/jellybot/widgets/book_sites_dialog.dart';
import 'package:fladder/screens/jellybot/widgets/jellybot_add_view.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

class _NoUser extends User {
  @override
  AccountModel? build() => null;
}

class _FakeActions extends JellybotBookActions {
  final stopped = <String>[];
  final added = <String>[];

  @override
  Future<Response<AddBookResultDto>> add(AddTitleDto group, List<String> releaseRefs) async {
    added.addAll(releaseRefs);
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

    testWidgets('a one-shot promises no next one', (tester) async {
      await show(tester, flow(AddFlowStep.confirming, of: _book(tomes: 0, chapters: 0)));
      expect(find.text('Livre · 1997'), findsOneWidget);
      expect(find.text('Les suivants arriveront tout seuls.'), findsNothing);
    });

    testWidgets('progress fits a phone', (tester) async {
      await show(tester, flow(AddFlowStep.committing));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('30 secondes'), findsOneWidget);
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
    const downloading = AdditionDto(type: AddTitleType.book, state: AdditionState.downloading);
    expect(additionStatusText(context, downloading), 'Téléchargement en cours');
    expect(additionProgressValue(downloading), isNull);
  });
}
