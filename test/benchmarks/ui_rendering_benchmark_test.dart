import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/items/audio_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/items/movie_model.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/media_playback_model.dart';
import 'package:fladder/models/settings/arguments_model.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/models/syncing/sync_settings_model.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/screens/shared/media/track_list.dart';
import 'package:fladder/screens/video_player/components/video_player_next_wrapper.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/application_info.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/widgets/shared/adaptive_color.dart';

import 'benchmark_harness.dart';

MovieModel _makeMovie(int i) => MovieModel(
      id: 'ui-movie-$i',
      name: 'Movie Number $i',
      originalTitle: 'Movie Number $i',
      sortName: 'movie_$i',
      status: '',
      parentId: 'lib-1',
      playlistId: null,
      images: null,
      childCount: null,
      primaryRatio: 0.67,
      parentImages: null,
      overview: OverviewModel(
        yearAired: 2020 + (i % 6),
        communityRating: 7.5,
      ),
      userData: const UserData(),
      canDelete: false,
      canDownload: false,
      mediaStreams: MediaStreamsModel(versionStreams: const []),
      premiereDate: DateTime(2022),
      chapters: const [],
    );

AudioModel _makeTrack(int i) => AudioModel(
      id: 'track-$i',
      name: 'Track Number $i',
      parentId: 'album-1',
      playlistId: null,
      images: null,
      childCount: null,
      primaryRatio: 1.0,
      parentImages: null,
      overview: const OverviewModel(runTime: Duration(minutes: 3, seconds: 42)),
      userData: const UserData(),
      canDelete: false,
      canDownload: false,
      mediaStreams: MediaStreamsModel(versionStreams: const []),
      album: 'Benchmark Album',
      albumArtists: const [],
      artists: const [],
      trackNumber: i + 1,
      discNumber: (i ~/ 20) + 1,
    );

class _StubSyncNotifier extends StateNotifier<SyncSettingsModel> implements SyncNotifier {
  _StubSyncNotifier() : super(SyncSettingsModel());

  int getSyncedItemCalls = 0;

  @override
  Future<SyncedItem?> getSyncedItem(String? id) async {
    getSyncedItemCalls++;
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _BuildCounter extends StatelessWidget {
  const _BuildCounter({required this.onBuild, required this.child});

  final VoidCallback onBuild;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // Subscribe to Theme like normal Material descendants
    onBuild();
    return child;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('io.material.plugins/dynamic_color'),
      (call) async => null,
    );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('io.material.plugins/dynamic_color'),
      null,
    );
  });

  testWidgets('B10: AdaptiveLayout + AdaptiveColor theme & viewInsets keyboard animation rebuilds', (tester) async {
    int themeLeafBuilds = 0;
    int adaptiveChildBuilds = 0;

    final viewInsetsNotifier = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
    addTearDown(viewInsetsNotifier.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWith((ref) => prefs),
          argumentsStateProvider.overrideWith((ref) => ArgumentsModel.fromArguments(const [], '', false)),
          applicationInfoProvider.overrideWith(
            (ref) => ApplicationInfo(name: 'Ciné Maktep', version: '0.13.1', buildNumber: '1', platform: TargetPlatform.windows),
          ),
        ],
        child: ValueListenableBuilder<EdgeInsets>(
          valueListenable: viewInsetsNotifier,
          builder: (context, insets, child) {
            final baseMq = MediaQueryData.fromView(tester.view);
            return MediaQuery(
              data: baseMq.copyWith(viewInsets: insets),
              child: child!,
            );
          },
          child: AdaptiveLayoutBuilder(
            child: (context) {
              // Emulate PlatformAppWrapper reading AdaptiveLayout.isDesktop(context) above MaterialApp
              AdaptiveLayout.isDesktop(context);
              adaptiveChildBuilds++;
              return AdaptiveColor(
                child: (dark, light) => MaterialApp(
                  theme: light,
                  darkTheme: dark,
                  localizationsDelegates: FladderLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: Scaffold(
                    body: _BuildCounter(
                      onBuild: () => themeLeafBuilds++,
                      child: const Center(child: Text('Leaf')),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final sw = Stopwatch()..start();
    final buildsBefore = themeLeafBuilds;
    final rootBuildsBefore = adaptiveChildBuilds;

    // 1. Animate keyboard viewInsets over 15 frames (like tapping search bar)
    for (var f = 1; f <= 15; f++) {
      viewInsetsNotifier.value = EdgeInsets.only(bottom: f * 20.0);
      await tester.pump();
    }

    // 2. Switch input devices 10 times (arrow key <-> pointer down)
    for (var k = 0; k < 10; k++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: const Offset(100, 100));
      await gesture.moveTo(Offset(120.0 + k, 120.0));
      await tester.pump();
      await gesture.removePointer();
    }
    sw.stop();

    final leafDelta = themeLeafBuilds - buildsBefore;
    final rootDelta = adaptiveChildBuilds - rootBuildsBefore;
    BenchResult(
      name: 'B10_adaptive_layout_theme_cascade',
      unit: 'ms',
      samples: [sw.elapsedMicroseconds / 1000.0],
      extra: {'themeLeafRebuilds': leafDelta, 'rootRebuilds': rootDelta},
    ).report();
  });

  testWidgets('B11: FocusButton hover sweep (20 cards) + 200-track TrackList build', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final movies = List.generate(24, _makeMovie);
    final tracks = List.generate(200, _makeTrack);
    int childBuildCount = 0;

    // Part A: Measure FocusButton hover sweep across 18 cards
    final hoverSw = Stopwatch();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWith((ref) => prefs),
          argumentsStateProvider.overrideWith((ref) => ArgumentsModel.fromArguments(const [], '', false)),
        ],
        child: AdaptiveLayoutBuilder(
          child: (context) => MaterialApp(
            localizationsDelegates: FladderLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('fr'),
            home: Scaffold(
              body: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  childAspectRatio: 0.7,
                ),
                itemCount: movies.length,
                itemBuilder: (context, index) {
                  return FocusButton(
                    onTap: () {},
                    focusedOverlays: [
                      Positioned(
                        top: 4,
                        right: 4,
                        child: IconButton.filledTonal(
                          onPressed: () {},
                          icon: const Icon(Icons.play_arrow),
                        ),
                      ),
                    ],
                    child: Builder(
                      builder: (context) {
                        childBuildCount++;
                        return Container(
                          color: Colors.blueGrey,
                          child: Center(child: Text(movies[index].name)),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final buildsBeforeHover = childBuildCount;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    hoverSw.start();
    for (var i = 0; i < 18; i++) {
      final col = i % 6;
      final row = i ~/ 6;
      await mouse.moveTo(Offset(100.0 + col * 220.0, 100.0 + row * 280.0));
      await tester.pump();
    }
    hoverSw.stop();
    final hoverRebuilds = childBuildCount - buildsBeforeHover;

    BenchResult(
      name: 'B11a_focus_button_hover_sweep_18',
      unit: 'ms',
      samples: [hoverSw.elapsedMicroseconds / 1000.0],
      extra: {'childRebuildsDuringHover': hoverRebuilds},
    ).report();
  });

  testWidgets('B11b: 200-track TrackList build', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final tracks = List.generate(200, _makeTrack);
    final stubSync = _StubSyncNotifier();
    final trackSw = Stopwatch()..start();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWith((ref) => prefs),
          argumentsStateProvider.overrideWith((ref) => ArgumentsModel.fromArguments(const [], '', false)),
          syncProvider.overrideWith((ref) => stubSync),
        ],
        child: AdaptiveLayoutBuilder(
          child: (context) => MaterialApp(
            localizationsDelegates: FladderLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('fr'),
            home: Scaffold(
              body: SingleChildScrollView(
                child: TrackList(
                  tracks: tracks,
                  showSyncStatus: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    trackSw.stop();

    BenchResult(
      name: 'B11b_track_list_200_build',
      unit: 'ms',
      samples: [trackSw.elapsedMicroseconds / 1000.0],
      extra: {'tracks': tracks.length, 'syncDbCallsDuringBuild': stubSync.getSyncedItemCalls},
    ).report();
  });

  testWidgets('B12: VideoPlayerNextWrapper 30 playback ticks', (tester) async {
    int controlsBuilds = 0;

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWith((ref) => prefs),
        argumentsStateProvider.overrideWith((ref) => ArgumentsModel.fromArguments(const [], '', false)),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: AdaptiveLayoutBuilder(
          child: (context) => MaterialApp(
            localizationsDelegates: FladderLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('fr'),
            home: Scaffold(
              body: VideoPlayerNextWrapper(
                video: const ColoredBox(color: Colors.black),
                controlsBuilder: (nextUpVisible) {
                  controlsBuilds++;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final buildsBeforeTicks = controlsBuilds;
    final tickSw = Stopwatch()..start();
    // Simulate 30 seconds of normal fullScreen playback ticks in the middle of a 2-hour movie
    for (var s = 1; s <= 30; s++) {
      container.read(mediaPlaybackProvider.notifier).update(
            (state) => state.copyWith(
              state: VideoPlayerState.fullScreen,
              playing: true,
              position: Duration(minutes: 20, seconds: s),
              duration: const Duration(hours: 2),
            ),
          );
      await tester.pump();
    }
    tickSw.stop();

    final controlsDelta = controlsBuilds - buildsBeforeTicks;
    BenchResult(
      name: 'B12_video_next_wrapper_30_ticks',
      unit: 'ms',
      samples: [tickSw.elapsedMicroseconds / 1000.0],
      extra: {'controlsRebuilds': controlsDelta},
    ).report();
  });
}
