import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide ConnectionState;

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/artist_model.dart';
import 'package:fladder/models/items/audio_model.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/items/series_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/items/artist_details_provider.dart';
import 'package:fladder/providers/items/series_details_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/image_sizing.dart';

import 'support/fake_jellyfin_server.dart';
import 'support/harness.dart';

/// The image, or the error that loading it ended with.
Future<Object> _resolve(ImageProvider provider) {
  final done = Completer<Object>();
  provider
      .resolve(ImageConfiguration.empty)
      .addListener(
        ImageStreamListener(
          (info, _) => done.isCompleted ? null : done.complete(info.image),
          onError: (error, _) => done.isCompleted ? null : done.complete(error),
        ),
      );
  return done.future.timeout(const Duration(seconds: 5));
}

ItemBaseModel _item(String id, BaseItemKind type) =>
    ItemBaseModel.fromBaseDto(BaseItemDto(id: id, name: id, type: type), null);

final _refProvider = Provider<Ref>((ref) => ref);

void main() {
  setUpBench();

  group('images', () {
    test('a sized network image loads with the app cache manager', () async {
      final result = await _resolve(
        ImageData(
          path: 'http://127.0.0.1:9/Items/a/Images/Primary',
          key: 'a',
        ).sizedImageProvider(const ImageRequestSize(width: 256, height: 384), BoxFit.cover),
      );
      expect(result, isNot(isA<AssertionError>()), reason: 'nothing listens there: only the connection may fail');
    });

    test('a downloaded image keeps its proportions', () async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 1000, 1500), Paint());
      final image = await recorder.endRecording().toImage(1000, 1500);
      final folder = Directory.systemTemp.createTempSync('fladder_test');
      addTearDown(() => folder.deleteSync(recursive: true));
      final file = File('${folder.path}/poster.png')
        ..writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      final result = await _resolve(
        ImageData(
          path: file.path,
          key: 'b',
        ).sizedImageProvider(const ImageRequestSize(width: 384, height: 512), BoxFit.cover),
      );
      expect((result as ui.Image).width / result.height, closeTo(2 / 3, 0.01));
    });
  });

  group('server', () {
    test('back online after an outage without a home address', () async {
      final server = await FakeJellyfinServer.start();
      addTearDown(server.stop);
      final container = await benchContainer();
      addTearDown(container.dispose);
      container.read(userProvider.notifier).loginUser(benchAccount(server.url));
      final connectivity = container.read(connectivityStatusProvider.notifier);
      await container.read(jellyApiProvider).systemInfoPublicGet();
      server.setFailing(['/System/Info/Public']);
      await Future.delayed(const Duration(milliseconds: 100));
      await connectivity.checkConnectivity(immediate: true);
      await connectivity.waitForProbe();
      expect(container.read(connectivityStatusProvider), ConnectionState.offline);
      server.setFailing([]);
      // The routine check runs at most every 30 s.
      await Future.delayed(const Duration(seconds: 31));
      await container.read(jellyApiProvider).usersUserIdViewsGet();
      await Future.delayed(const Duration(seconds: 1));
      expect(container.read(connectivityStatusProvider), ConnectionState.wifi);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('an unreachable server leaves no uncaught error', () async {
      final uncaught = <Object>[];
      await runZonedGuarded(() async {
        final container = await benchContainer();
        container.read(userProvider.notifier).loginUser(benchAccount('http://127.0.0.1:9'));
        await container.read(dashboardProvider.notifier).refreshDashboard();
        expect(container.read(dashboardProvider).error, isNotNull);
        container.listen(seriesDetailsProvider('s'), (_, _) {});
        await container
            .read(seriesDetailsProvider('s').notifier)
            .fetchDetails(_item('s', BaseItemKind.series) as SeriesModel);
        await Future.delayed(const Duration(seconds: 2));
      }, (error, _) => uncaught.add(error));
      expect(uncaught, isEmpty);
    }, timeout: const Timeout(Duration(minutes: 1)));

    test('similar artists arriving last keep the favourite tracks', () async {
      final server = await FakeJellyfinServer.start();
      addTearDown(server.stop);
      final container = await benchContainer();
      addTearDown(container.dispose);
      container.read(userProvider.notifier).loginUser(benchAccount(server.url));
      final track = _item('t', BaseItemKind.audio);
      container.listen(artistDetailsProvider('a'), (_, _) {});
      final notifier = container.read(artistDetailsProvider('a').notifier);
      // ignore: invalid_use_of_protected_member
      notifier.state = (_item('a', BaseItemKind.musicartist) as ArtistModel).copyWith(
        favoriteTracks: [track as AudioModel],
      );
      await notifier.fetchSimilarArtists();
      expect(container.read(artistDetailsProvider('a'))?.favoriteTracks, hasLength(1));
    });
  });

  test('a subtitle track keeps its id when the item is fetched again', () async {
    final container = await benchContainer();
    addTearDown(container.dispose);
    String id() => MediaStreamsModel.fromMediaStreamsList([
      // ignore: prefer_const_constructors
      MediaSourceInfo(
        // ignore: prefer_const_constructors
        mediaStreams: [MediaStream(type: MediaStreamType.subtitle, index: 3, codec: 'subrip', language: 'fre')],
      ),
    ], container.read(_refProvider)).versionStreams.single.subStreams.single.id;
    expect(id(), id());
  });

  testWidgets('hovering a FocusButton fades its overlays in and out, and a tap has its ink', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 100,
            child: FocusButton(
              onTap: () => taps++,
              focusedOverlays: const [Text('overlay')],
              child: const ColoredBox(color: Colors.blue),
            ),
          ),
        ),
      ),
    );
    double opacity() => tester
        .widgetList<FadeTransition>(
          find.descendant(
            of: find.byType(FocusButton),
            matching: find.ancestor(of: find.text('overlay'), matching: find.byType(FadeTransition)),
          ),
        )
        .fold(1, (total, widget) => total * widget.opacity.value);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(FocusButton)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(), 1);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(opacity(), 0);
    expect(find.descendant(of: find.byType(FocusButton), matching: find.byType(InkWell)), findsOneWidget);
    await tester.tap(find.byType(FocusButton));
    expect(taps, 1);
    await tester.pumpAndSettle();
  });
}
