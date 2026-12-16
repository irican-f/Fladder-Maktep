import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/enum_models.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/models/syncing/sync_settings_model.dart';
import 'package:fladder/providers/anime_markers_provider.dart';
import 'package:fladder/providers/sync/sync_provider_helpers.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/screens/shared/media/episode_details_list.dart';
import 'package:fladder/screens/shared/media/episode_posters.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

const _series = '10829303689bc2df09cdb793eda674cc';

// The live Moonbase answer for Ace of the Diamond: canon episodes carry no kind, only recap and audio.
const _body =
    '{"enabled":true,"matched":true,"slug":"ace-diamond","pending":false,"recapKnown":true,'
    '"episodes":{"bf23e4764a8242f3e55c44c9527bdaf8":{"recap":false,"audio":"Subbed"},'
    '"ab544b393c6a3bb1c44b7f99ea0940f1":{"recap":false,"audio":"Subbed"}},'
    '"seasons":{"3f871c5fb366d19ef2e8c516536f8e06":{"audio":"Subbed"}},"placement":"below","labelStyle":"full"}';

EpisodeModel _episode(String id, int number) => EpisodeModel(
  seriesName: 'Ace of the Diamond',
  season: 1,
  episode: number,
  episodeEnd: null,
  location: ItemLocation.filesystem,
  name: 'E$number',
  id: id,
  overview: const OverviewModel(),
  parentId: _series,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: const UserData(),
  parentImages: null,
  mediaStreams: MediaStreamsModel(versionStreams: []),
);

final _episodes = [_episode('bf23e4764a8242f3e55c44c9527bdaf8', 1), _episode('ab544b393c6a3bb1c44b7f99ea0940f1', 4)];

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        animeMarkersProvider.overrideWith((ref, seriesId) async => animeMarkersFromJson(jsonDecode(_body))),
        syncedItemProvider.overrideWith((ref, item) => Stream.value(null)),
        syncProvider.overrideWith((ref) => _NoSync()),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: FladderLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AdaptiveLayout(
          data: const AdaptiveLayoutModel(
            viewSize: ViewSize.desktop,
            layoutMode: LayoutMode.single,
            inputDevice: InputDevice.pointer,
            platform: TargetPlatform.windows,
            isDesktop: true,
            posterDefaults: PosterDefaults(size: 350, ratio: 0.55),
            controller: {},
            sideBarWidth: 0,
            topBarHeight: 0,
            statusBarHeight: 0,
          ),
          child: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Sync without its database: nothing is synced.
class _NoSync extends StateNotifier<SyncSettingsModel> implements SyncNotifier {
  _NoSync() : super(SyncSettingsModel());

  @override
  Future<SyncedItem?> getSyncedItem(String? id) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('series carousel shows VO on Moonbase-subbed episodes', (tester) async {
    await _pump(tester, EpisodePosters(contentPadding: EdgeInsets.zero, playEpisode: (_) {}, episodes: _episodes));
    expect(find.text('VO'), findsNWidgets(2));
  });

  for (final viewType in EpisodeDetailsViewType.values) {
    testWidgets('season ${viewType.name} shows VO on Moonbase-subbed episodes', (tester) async {
      await _pump(tester, EpisodeDetailsList(viewType: viewType, episodes: _episodes));
      expect(find.text('VO'), findsNWidgets(2));
    });
  }
}
