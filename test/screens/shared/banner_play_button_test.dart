import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/screens/shared/media/banner_play_button.dart';
import 'package:fladder/screens/shared/media/components/media_play_button.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

void main() {
  BookModel book({required bool? canDownload}) => BookModel(
    name: 'Candide',
    id: 'candide',
    parentName: null,
    overview: const OverviewModel(),
    parentId: null,
    playlistId: null,
    images: null,
    childCount: null,
    primaryRatio: null,
    userData: const UserData(playbackPositionTicks: 30000, progress: 1),
    canDownload: canDownload,
    canDelete: false,
  );

  Future<void> pump(WidgetTester tester, BookModel item) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AdaptiveLayout(
            data: const AdaptiveLayoutModel(
              viewSize: ViewSize.desktop,
              layoutMode: LayoutMode.dual,
              inputDevice: InputDevice.pointer,
              platform: TargetPlatform.windows,
              isDesktop: true,
              posterDefaults: PosterDefaults(size: 350, ratio: 0.55),
              controller: {},
              sideBarWidth: 0,
              topBarHeight: 0,
              statusBarHeight: 0,
            ),
            child: child!,
          ),
          home: Scaffold(body: BannerPlayButton(item: item)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('"Continuer" on a book needs the right to download it', (tester) async {
    await pump(tester, book(canDownload: true));
    expect(find.byType(MediaPlayButton), findsOneWidget);
    await pump(tester, book(canDownload: false));
    expect(find.byType(MediaPlayButton), findsNothing);
    // Not said by the server: offered, as before.
    await pump(tester, book(canDownload: null));
    expect(find.byType(MediaPlayButton), findsOneWidget);
  });
}
