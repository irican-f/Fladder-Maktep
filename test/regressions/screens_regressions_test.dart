import 'package:auto_route/auto_route.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/library_filter_model.dart';
import 'package:fladder/models/playback/direct_playback_model.dart';
import 'package:fladder/models/playback/playback_queue_state.dart';
import 'package:fladder/models/recommended_model.dart';
import 'package:fladder/models/seerr/seerr_dashboard_model.dart';
import 'package:fladder/models/seerr_credentials_model.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/providers/library_screen_provider.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/providers/search_provider.dart';
import 'package:fladder/providers/seerr/seerr_details_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/screens/library_search/library_search_screen.dart';
import 'package:fladder/screens/video_player/components/audio_player_queue_dialog.dart';
import 'package:fladder/seerr/seerr_models.dart';

import 'support/dashboard_app.dart';
import 'support/fake_jellyfin_server.dart';
import 'support/harness.dart';

ItemBaseModel _item(String id, BaseItemKind type) =>
    ItemBaseModel.fromBaseDto(BaseItemDto(id: id, name: id, type: type), null);

void main() {
  setUpBench();

  group('server', () {
    late FakeJellyfinServer server;
    late ProviderContainer container;

    setUp(() async {
      server = await FakeJellyfinServer.start();
      container = await benchContainer();
      container
          .read(userProvider.notifier)
          .loginUser(
            benchAccount(server.url).copyWith(
              seerrCredentials: SeerrCredentialsModel(serverUrl: server.url, apiKey: 'key'),
            ),
          );
    });
    tearDown(() {
      container.dispose();
      server.stop();
    });

    Map<String, Object> show({int? status, List<Object> seasons = const []}) => {
      'id': 7,
      'name': 'Show',
      'overview': 'Overview',
      if (status != null) 'mediaInfo': {'id': 1, 'tmdbId': 7, 'status': status, 'seasons': seasons},
    };

    Future<SeerrDetailsProvider> openShow() async {
      final details = seerrDetailsProvider(tmdbId: 7, mediaType: SeerrMediaType.tvshow);
      container.listen(details, (_, _) {});
      await container.read(details.notifier).fetch();
      return details;
    }

    test('a Seerr page follows the status of the request', () async {
      server.setAnswer(
        '/api/v1/tv/7',
        show(
          status: 2,
          seasons: [
            {'id': 1, 'seasonNumber': 1, 'status': 2},
          ],
        ),
      );
      final details = await openShow();
      expect(container.read(details).poster?.mediaStatus, SeerrMediaStatus.pending);
      expect(container.read(details).poster?.seasonStatuses, {1: SeerrMediaStatus.pending});

      server.setAnswer('/api/v1/tv/7', show(status: 5));
      await container.read(details.notifier).fetch();
      expect(container.read(details).poster?.mediaStatus, SeerrMediaStatus.available);

      // The request removed: nothing is left of it, seasons included.
      server.setAnswer('/api/v1/tv/7', show());
      await container.read(details.notifier).fetch();
      expect(container.read(details).poster?.mediaStatus, SeerrMediaStatus.unknown);
      expect(container.read(details).poster?.seasonStatuses ?? const {}, isEmpty);
    });

    test('a Seerr page shows its details when its other requests fail', () async {
      server.setAnswer('/api/v1/tv/7', show(status: 5));
      // Not the expected shape: reading it throws.
      for (final path in ['ratings', 'recommendations', 'similar']) {
        server.setAnswer('/api/v1/tv/7/$path', ['unexpected']);
      }
      try {
        await openShow();
      } catch (_) {}
      final details = container.read(seerrDetailsProvider(tmdbId: 7, mediaType: SeerrMediaType.tvshow));
      expect(details.poster?.title, 'Show');
    });

    test('a mixed library has its next-up row', () async {
      final mixed = ViewModel.fromBodyDto(
        const BaseItemDto(id: 'mixed', name: 'mixed', playAccess: PlayAccess.full),
        container.read(_refProvider),
      );
      final library = container.read(libraryScreenProvider.notifier);
      await library.loadRecommendations(mixed);
      expect(container.read(libraryScreenProvider).recommendations.map((e) => e.name), contains(isA<NextUp>()));
    });

    test('a search returns every match', () async {
      server.setAnswer('/Items', fakeQuery(150, prefix: 'found'));
      container.read(searchProvider.notifier).setQuery('found');
      await container.read(searchProvider.notifier).searchQuery();
      expect(container.read(searchProvider).results.values.expand((e) => e), hasLength(150));
    });
  });

  testWidgets('the audio queue follows a removal and a move', (tester) async {
    // Flutter warns that this dialog's tiles hide their ink under a coloured box: a matter of looks.
    final reportError = FlutterError.onError!;
    FlutterError.onError = (details) =>
        '${details.exception}'.startsWith('ListTile background') ? null : reportError(details);
    addTearDown(() => FlutterError.onError = reportError);
    final tracks = [for (final name in 'abcd'.split('')) _item('track $name', BaseItemKind.audio)];
    await tester.pumpWidget(
      pageApp(
        PageInfo(
          'Queue',
          builder: (_) => Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () {
                ref.read(playBackModel.notifier).state = DirectPlaybackModel(
                  item: tracks.first,
                  media: null,
                  playbackQueue: PlaybackQueueState.fromQueue([
                    tracks.first,
                  ], initialItemId: tracks.first.id).addToNextUp(tracks.skip(1).toList()),
                );
                showAudioQueueDialog(context, onSectionReorder: (_, _, _) async {}, playSelected: (_) {});
              },
              child: const Text('open'),
            ),
          ),
        ),
        await SharedPreferences.getInstance(),
        // Not started: that needs the native player.
        overrides: [videoPlayerProvider.overrideWith(VideoPlayerNotifier.new)],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('track b'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(AudioQueueDialog)));
    final player = container.read(videoPlayerProvider.notifier);
    await player.removeAudioQueueSectionItem(AudioQueueSection.nextUp, 0);
    await tester.pumpAndSettle();
    expect(find.text('track b'), findsNothing);
    expect(tester.getTopLeft(find.text('track c')).dy, lessThan(tester.getTopLeft(find.text('track d')).dy));
    await player.reorderAudioQueueSection(AudioQueueSection.nextUp, 0, 2);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('track c')).dy, greaterThan(tester.getTopLeft(find.text('track d')).dy));

    // The position moves every second: the queue must not be built again for it.
    final body = find.byWidgetPredicate((widget) => '${widget.runtimeType}' == '_AudioQueueDialogBody');
    final built = tester.widget(body);
    container
        .read(mediaPlaybackProvider.notifier)
        .update((state) => state.copyWith(position: const Duration(seconds: 9)));
    await tester.pump();
    expect(tester.widget(body), same(built));
    // Before the test ends: the binding checks it.
    FlutterError.onError = reportError;
  });

  testWidgets('the top of a library stays shaded once its header hides', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 720)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: pageApp(
          PageInfo('Library', builder: (_) => const LibrarySearchScreen(parentId: ['films'])),
          await SharedPreferences.getInstance(),
          phone: true,
          overrides: [librarySearchProvider.overrideWith((ref, key) => _LoadedLibrary(ref))],
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -60));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pump(const Duration(seconds: 1));
    final pixels = (await tester.runAsync(() async {
      final image = await (boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      return image.toByteData();
    }))!;
    int brightness(int x, int y) =>
        [0, 1, 2].fold(0, (sum, channel) => sum + pixels.getUint8((y * 400 + x) * 4 + channel));
    // Both on the first poster, whose colour is the same all over.
    expect(brightness(100, 2), greaterThan(brightness(100, 150) + 100));
  });
}

class _LoadedLibrary extends LibrarySearchNotifier {
  _LoadedLibrary(super.ref) {
    state = state.copyWith(posters: [for (var i = 0; i < 200; i++) _item('film $i', BaseItemKind.movie)]);
  }

  @override
  Future<void> initRefresh({
    required List<String> parentIds,
    LibraryFilterModel? filters,
    bool browseCatalogue = false,
  }) async {}

  @override
  Future<void> loadMore({bool? init}) async {}
}

final _refProvider = Provider<Ref>((ref) => ref);
