import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/jellybot_additions_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/jellybot/widgets/book_language_badge.dart';
import 'package:fladder/screens/jellybot/widgets/jellybot_my_adds_view.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

class _NoUser extends User {
  @override
  AccountModel? build() => null;
}

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required bool canAdd,
    List<AdditionDto> additions = const [],
    InputDevice input = InputDevice.touch,
    ProviderContainer? container,
  }) async {
    final app = MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: FladderLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => AdaptiveLayout(
        data: AdaptiveLayoutModel(
          viewSize: ViewSize.phone,
          layoutMode: LayoutMode.single,
          inputDevice: input,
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
      home: Scaffold(body: JellybotMyAddsView(onAdd: () {})),
    );
    await tester.pumpWidget(
      container != null
          ? UncontrolledProviderScope(container: container, child: app)
          : ProviderScope(
              key: ValueKey(canAdd),
              overrides: [
                userProvider.overrideWith(_NoUser.new),
                jellybotCanAddProvider.overrideWith((ref) async => canAdd),
                jellybotAdditionsProvider.overrideWith((ref, arg) async => additions),
              ],
              child: app,
            ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('empty Mes ajouts: a button only for who can add', (tester) async {
    await pump(tester, canAdd: true);
    expect(find.widgetWithText(FilledButton, 'Ajouter'), findsOneWidget);
    await pump(tester, canAdd: false);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining("Demandez l'accès"), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with a remote the first line has the focus; the language of each book, once', (tester) async {
    final additions = [
      AdditionDto(
        id: '1',
        title: 'Solo Leveling (EN)',
        type: AddTitleType.book,
        language: 'en',
        createdAt: DateTime(2026),
      ),
      AdditionDto(id: '2', title: 'One Piece', type: AddTitleType.book, language: 'fr', createdAt: DateTime(2026)),
      AdditionDto(id: '3', title: 'Naruto (EN)', type: AddTitleType.book, createdAt: DateTime(2026)),
      AdditionDto(id: '4', title: 'Bleach', type: AddTitleType.book, language: 'xx', createdAt: DateTime(2026)),
      AdditionDto(id: '5', title: 'Dune', type: AddTitleType.movie, language: 'en', createdAt: DateTime(2026)),
    ];
    await pump(tester, canAdd: true, additions: additions, input: InputDevice.dPad);
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus!;
    expect(focused.rect.overlaps(tester.getRect(find.text('Solo Leveling'))), isTrue);
    expect(find.text('Anglais'), findsOneWidget);
    expect(find.text('Français'), findsOneWidget);
    // Its language is not known: its mark is all there is to tell.
    expect(find.text('Naruto (EN)'), findsOneWidget);
    expect(find.byType(BookLanguageBadge), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('refreshes when it opens, when it comes back, and every 30 s while on screen', (tester) async {
    var asked = 0;
    final container = ProviderContainer(
      overrides: [
        userProvider.overrideWith(_NoUser.new),
        jellybotCanAddProvider.overrideWith((ref) async => true),
        jellybotAdditionsProvider.overrideWith((ref, arg) async {
          asked++;
          return [AdditionDto(id: '1', title: 'Dune $asked', type: AddTitleType.movie, createdAt: DateTime(2026))];
        }),
      ],
    );
    addTearDown(container.dispose);
    // The counter on the tab, there before the page.
    container.listen(jellybotMyAddsBadgeProvider, (_, _) {});
    await tester.pump();
    expect(asked, 1);

    await pump(tester, canAdd: true, container: container);
    await tester.pump();
    expect(find.text('Dune 2'), findsOneWidget);

    void go(List<AppLifecycleState> states) => states.forEach(tester.binding.handleAppLifecycleStateChanged);
    // Another window has the focus: still on screen.
    go([AppLifecycleState.inactive]);
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(find.text('Dune 3'), findsOneWidget);

    go([AppLifecycleState.hidden, AppLifecycleState.paused]);
    await tester.pump(const Duration(seconds: 90));
    expect(asked, 3);
    go([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await tester.pump();
    await tester.pump();
    expect(asked, 4);
    await tester.pumpWidget(const SizedBox());
  });
}
