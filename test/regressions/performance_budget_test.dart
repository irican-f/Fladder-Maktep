import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/seerr_credentials_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/items/movies_details_provider.dart';
import 'package:fladder/providers/items/series_details_provider.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/providers/seerr/seerr_details_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/shared/media/poster_widget.dart';
import 'package:fladder/seerr/seerr_models.dart';
import 'package:fladder/util/focus_provider.dart';

import 'support/dashboard_app.dart';
import 'support/fake_jellyfin_server.dart';
import 'support/harness.dart';

/// Limits that do not depend on the machine: requests waited for one after the other, requests sent, posters built.
/// Over one of them, make the new code cheaper; raise the limit only for a cost that was chosen, and say why here.
void main() {
  setUpBench();

  group('round trips', () {
    // Long enough for the work between two answers not to count.
    const latency = Duration(milliseconds: 250);
    late FakeJellyfinServer server;

    setUpAll(() async => server = await FakeJellyfinServer.start());
    tearDownAll(() => server.stop());

    /// How many answers [open] waits for one after the other: the best of three runs, the first one warming up.
    Future<({double first, double all, int requests})> measure(
      Future<void> Function(ProviderContainer container, void Function() firstShown) open, {
      Future<void> Function(ProviderContainer container)? prepare,
    }) async {
      var (first, all, requests) = (double.infinity, double.infinity, 0);
      for (var run = 0; run < 3; run++) {
        server.setLatency(Duration.zero);
        final container = await benchContainer();
        container
            .read(userProvider.notifier)
            .loginUser(
              benchAccount(server.url).copyWith(
                seerrCredentials: SeerrCredentialsModel(serverUrl: server.url, apiKey: 'key'),
              ),
            );
        await container.read(jellyApiProvider).systemInfoPublicGet();
        await prepare?.call(container);
        await server.takeRequestCount();
        server.setLatency(latency);
        final watch = Stopwatch()..start();
        double elapsed() => watch.elapsedMicroseconds / latency.inMicroseconds;
        double? shown;
        await open(container, () => shown ??= elapsed());
        final total = elapsed();
        requests = await server.takeRequestCount();
        container.dispose();
        if (total < all) all = total;
        if ((shown ?? total) < first) first = shown ?? total;
      }
      print('BUDGET first ${first.toStringAsFixed(2)}, all ${all.toStringAsFixed(2)} round trips, $requests requests');
      return (first: first, all: all, requests: requests);
    }

    test('dashboard', () async {
      final result = await measure((container, firstShown) async {
        container.listen(dashboardProvider, (_, next) {
          if (next.loadedSections.contains(DashboardSorting.nextUp)) firstShown();
        });
        // What the Accueil does when it opens.
        await container.read(userProvider.notifier).updateInformation();
        await container.read(dashboardProvider.notifier).refreshDashboard();
      });
      // One for the account, asked in four requests at once, then the rows.
      expect(result.first, lessThan(2.6));
      expect(result.all, lessThan(3.6));
      expect(result.requests, lessThanOrEqualTo(26));
    });

    ItemBaseModel? item;
    Future<void> load(ProviderContainer container, String id) async =>
        item = (await container.read(jellyApiProvider).usersUserIdItemsItemIdGet(itemId: id)).bodyOrThrow;

    test('series page', () async {
      final result = await measure(prepare: (container) => load(container, 'Series1'), (container, firstShown) async {
        final provider = seriesDetailsProvider(item!.id);
        container.listen(provider, (_, next) {
          if (next?.availableEpisodes?.isNotEmpty == true) firstShown();
        });
        await container.read(provider.notifier).fetchDetails(item!);
      });
      expect(result.all, lessThan(1.6));
      expect(result.requests, lessThanOrEqualTo(8));
    });

    test('movie page', () async {
      final result = await measure(prepare: (container) => load(container, 'Movie1'), (container, firstShown) async {
        final provider = movieDetailsProvider(item!.id);
        container.listen(provider, (_, _) {});
        await container.read(provider.notifier).fetchDetails(item!);
      });
      expect(result.all, lessThan(1.6));
      expect(result.requests, lessThanOrEqualTo(6));
    });

    test('Seerr page', () async {
      server.setAnswer('/api/v1/tv/7', {'id': 7, 'name': 'Show'});
      final result = await measure((container, firstShown) async {
        final provider = seerrDetailsProvider(tmdbId: 7, mediaType: SeerrMediaType.tvshow);
        // Opening it fetches.
        container.listen(provider, (_, next) {
          if (next.poster != null) firstShown();
        }, fireImmediately: true);
        while (container.read(provider).poster == null) {
          await Future.delayed(const Duration(milliseconds: 5));
        }
      });
      expect(result.all, lessThan(1.6));
      expect(result.requests, lessThanOrEqualTo(6));
    });

    test('library', () async {
      final result = await measure((container, firstShown) async {
        final provider = librarySearchProvider(const Key('budget'));
        container.listen(provider, (_, next) {
          if (next.posters.isNotEmpty) firstShown();
        });
        await container.read(provider.notifier).initRefresh(parentIds: ['films']);
      });
      expect(result.first, lessThan(2.6));
      expect(result.requests, lessThanOrEqualTo(6));
    });
  });

  test('a request does not wait for the routine check of a home address that never answers', () async {
    final server = await FakeJellyfinServer.start();
    addTearDown(server.stop);
    final home = await FakeJellyfinServer.start(hangs: true);
    addTearDown(home.stop);
    final container = await benchContainer();
    addTearDown(container.dispose);
    container.read(userProvider.notifier).loginUser(benchAccount(server.url, localUrl: home.url));
    final api = container.read(jellyApiProvider);
    await api.systemInfoPublicGet();
    await container.read(connectivityStatusProvider.notifier).waitForProbe();
    // The next request after 30 s starts the check, which takes 2 s to give up.
    await Future.delayed(const Duration(seconds: 31));
    await api.systemInfoPublicGet();
    await Future.delayed(const Duration(milliseconds: 5));
    final watch = Stopwatch()..start();
    await api.systemInfoPublicGet();
    expect(watch.elapsedMilliseconds, lessThan(1000));
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('the dashboard only builds the posters near the screen', (tester) async {
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(dashboardApp(await SharedPreferences.getInstance()));
    await tester.pump();
    final posters = find.byType(PosterWidget, skipOffstage: false).evaluate().length;
    print('BUDGET $posters posters');
    expect(posters, greaterThan(0));
    // 13 rows of 16 posters.
    expect(posters, lessThanOrEqualTo(40));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('hovering a button again does not build it again', (tester) async {
    var builds = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 100,
            child: FocusButton(
              onTap: () {},
              focusedOverlaysBuilder: (_) {
                builds++;
                return const [Text('overlay')];
              },
              child: Builder(
                builder: (_) {
                  builds++;
                  return const Text('child');
                },
              ),
            ),
          ),
        ),
      ),
    );
    // Overlays nobody has seen yet cost nothing.
    expect(builds, 1);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    for (var i = 0; i < 5; i++) {
      await mouse.moveTo(tester.getCenter(find.byType(FocusButton)));
      await tester.pumpAndSettle();
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
    }
    expect(builds, 2);
  });
}
