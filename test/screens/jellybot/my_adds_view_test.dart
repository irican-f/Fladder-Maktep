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
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        key: ValueKey(canAdd),
        overrides: [
          userProvider.overrideWith(_NoUser.new),
          jellybotCanAddProvider.overrideWith((ref) async => canAdd),
          jellybotAdditionsProvider.overrideWith((ref, arg) async => additions),
        ],
        child: MaterialApp(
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
        ),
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

  testWidgets('with a remote the first line has the focus; the language is said once', (tester) async {
    final additions = [
      AdditionDto(
        id: '1',
        title: 'Solo Leveling (EN)',
        type: AddTitleType.book,
        language: 'en',
        createdAt: DateTime(2026),
      ),
      AdditionDto(id: '2', title: 'Solo Leveling', type: AddTitleType.book, language: 'fr', createdAt: DateTime(2026)),
    ];
    await pump(tester, canAdd: true, additions: additions, input: InputDevice.dPad);
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus!;
    expect(focused.rect.overlaps(tester.getRect(find.text('Solo Leveling (EN)'))), isTrue);
    expect(find.textContaining('(EN)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
