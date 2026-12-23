import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';

import 'package:fladder/jellyfin/client_mapping.dart';
import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart' as enums;
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' as dto;
import 'package:fladder/l10n/generated/app_localizations_fr.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/items/movie_model.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/library_filter_model.dart';
import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/screens/library_search/widgets/library_views.dart';
import 'package:fladder/seerr/seerr_json_converter.dart';
import 'package:fladder/seerr/seerr_models.dart';
import 'package:fladder/util/header_generate.dart';
import 'package:fladder/util/humanize_duration.dart';
import 'package:fladder/util/image_sizing.dart';
import 'package:fladder/util/library_badges.dart';
import 'package:fladder/util/list_extensions.dart';
import 'package:fladder/util/map_bool_helper.dart';
import 'package:fladder/util/size_formatting.dart';
import 'package:fladder/util/string_extensions.dart';
import 'package:fladder/util/vtt_parser.dart';

import 'benchmark_harness.dart';

List<Map<String, dynamic>> _buildRawBaseItemJsonList(int count) {
  return List.generate(count, (i) {
    final isEpisode = i.isOdd;
    return <String, dynamic>{
      'Id': 'item-${i.toString().padLeft(5, '0')}',
      'Name': isEpisode ? 'Episode $i — Le Grand Retour' : 'Film $i — Horizon Infini',
      'SortName': 'item_${i.toString().padLeft(5, '0')}',
      'Type': isEpisode ? 'Episode' : 'Movie',
      'SeriesId': isEpisode ? 'series-${i ~/ 10}' : null,
      'SeriesName': isEpisode ? 'Series ${i ~/ 10}' : null,
      'SeasonId': isEpisode ? 'season-${i ~/ 5}' : null,
      'ParentIndexNumber': isEpisode ? (i % 8) + 1 : null,
      'IndexNumber': isEpisode ? (i % 24) + 1 : null,
      'ProductionYear': 2000 + (i % 26),
      'DateCreated': '2025-0${(i % 9) + 1}-${((i % 28) + 1).toString().padLeft(2, '0')}T12:00:00.000Z',
      'CommunityRating': 5.0 + (i % 50) / 10.0,
      'CriticRating': 40.0 + (i % 60),
      'OfficialRating': i % 3 == 0 ? 'PG-13' : 'R',
      'Overview': 'Detailed overview text for item $i with enough length to represent a typical Jellyfin payload.',
      'Genres': ['Action', 'Sci-Fi', 'Drama', 'Thriller', 'Adventure', 'Comedy', 'Mystery']
          .sublist(i % 3, (i % 3) + 4),
      'Tags': ['4k', 'hdr', 'french', 'atmos', 'remux', 'favorite'].sublist(i % 2, (i % 2) + 4),
      'ImageTags': {
        'Primary': 'prim_tag_$i',
        'Thumb': 'thumb_tag_$i',
        'Logo': 'logo_tag_$i',
      },
      'BackdropImageTags': List.generate(5, (b) => 'bd_${i}_$b'),
      'ImageBlurHashes': {
        'Primary': {'prim_tag_$i': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
        'Thumb': {'thumb_tag_$i': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
        'Logo': {'logo_tag_$i': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
        'Backdrop': {
          for (var b = 0; b < 5; b++) 'bd_${i}_$b': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj',
        },
      },
      'People': List.generate(
        8,
        (p) => {
          'Id': 'person-${(i * 8 + p) % 200}',
          'Name': 'Actor Name $p',
          'Role': 'Character $p',
          'Type': 'Actor',
          'PrimaryImageTag': 'p_tag_$p',
        },
      ),
      'Chapters': List.generate(
        15,
        (c) => {
          'Name': 'Chapter ${c + 1}',
          'StartPositionTicks': c * 3000000000,
          'ImageTag': 'ch_tag_${i}_$c',
        },
      ),
      'MediaSources': [
        {
          'Id': 'src-$i',
          'Name': '4K Remux',
          'Path': '/media/movies/item_$i.mkv',
          'Container': 'mkv',
          'Size': 12345678900,
          'Bitrate': 25000000,
          'MediaStreams': [
            {
              'Type': 'Video',
              'Index': 0,
              'Codec': 'hevc',
              'Width': 3840,
              'Height': 2160,
              'DisplayTitle': '4K HEVC HDR',
              'IsDefault': true,
              'IsExternal': false,
            },
            for (var a = 1; a <= 4; a++)
              {
                'Type': 'Audio',
                'Index': a,
                'Codec': 'eac3',
                'Language': a == 1 ? 'fre' : 'eng',
                'DisplayTitle': 'Audio Track $a',
                'Channels': 6,
                'IsDefault': a == 1,
                'IsExternal': false,
              },
            for (var s = 5; s < 20; s++)
              {
                'Type': 'Subtitle',
                'Index': s,
                'Codec': 'subrip',
                'Language': s.isEven ? 'fre' : 'eng',
                'DisplayTitle': 'Subtitle Track $s',
                'IsDefault': s == 5,
                'IsExternal': s >= 15,
                'DeliveryUrl': '/Videos/item-$i/src-$i/Subtitles/$s/0/Stream.vtt?api_key=abc',
              },
          ],
        },
      ],
      'UserData': {
        'Played': i % 4 == 0,
        'IsFavorite': i % 7 == 0,
        'PlaybackPositionTicks': i % 5 == 0 ? 18000000000 : 0,
        'PlayedPercentage': i % 5 == 0 ? 42.5 : 0.0,
      },
      'RunTimeTicks': 72000000000,
    };
  });
}

String _generateVttFile(int cueCount) {
  final sb = StringBuffer('WEBVTT\n\n');
  for (var i = 0; i < cueCount; i++) {
    final startSec = i * 3;
    final endSec = startSec + 2;
    String fmt(int s) {
      final h = (s ~/ 3600).toString().padLeft(2, '0');
      final m = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
      final sec = (s % 60).toString().padLeft(2, '0');
      return '$h:$m:$sec.000';
    }

    sb.writeln('${i + 1}');
    sb.writeln('${fmt(startSec)} --> ${fmt(endSec)} align:center line:90%');
    sb.writeln('<i>Dialogue line $i &amp; subtitle text &lt;check&gt;</i>');
    sb.writeln();
  }
  return sb.toString();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    await initializeDateFormatting('fr');
    await initializeDateFormatting('en');
    tempDir = await Directory.systemTemp.createTemp('fladder_bench_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  test('B1: Jellyfin Chopper JSON converter (500 BaseItemDto payload)', () async {
    generatedMapping.putIfAbsent(dto.BaseItemDtoQueryResult, () => dto.BaseItemDtoQueryResult.fromJsonFactory);
    final payloadMap = <String, dynamic>{
      'Items': _buildRawBaseItemJsonList(500),
      'TotalRecordCount': 500,
      'StartIndex': 0,
    };
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(payloadMap)));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final jellyApi = container.read(jellyApiProvider).api;
    final converter = jellyApi.client.converter!;
    final httpRes = http.Response.bytes(
      bytes,
      200,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

    int itemCount = 0;
    await measureAsync(
      'B1_jellyfin_json_convert_500',
      () async {
        final raw = chopper.Response<dynamic>(httpRes, httpRes.body);
        final res = await converter.convertResponse<dto.BaseItemDtoQueryResult, dto.BaseItemDtoQueryResult>(raw);
        itemCount = res.body?.items?.length ?? 0;
      },
      warmup: 2,
      runs: 5,
      extraBuilder: () => {'items': itemCount, 'bytes': bytes.length},
    );
    expect(itemCount, 500);
  });

  test('B2: SeerrJsonConverter (200 SeerrWatchProvider list)', () async {
    final rawList = List.generate(
      200,
      (i) => {
        'displayPriority': i,
        'logoPath': '/logo_$i.png',
        'id': i + 1,
        'name': 'Provider $i',
      },
    );
    final jsonStr = jsonEncode(rawList);
    final httpRes = http.Response(
      jsonStr,
      200,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
    const converter = SeerrJsonConverter();

    int decodedCount = 0;
    await measureAsync(
      'B2_seerr_json_convert_200x50',
      () async {
        for (var k = 0; k < 50; k++) {
          final raw = chopper.Response<dynamic>(httpRes, jsonStr);
          final res = await converter.convertResponse<List<SeerrWatchProvider>, SeerrWatchProvider>(raw);
          decodedCount = res.body?.length ?? 0;
        }
      },
      warmup: 2,
      runs: 7,
      extraBuilder: () => {'itemsPerCall': decodedCount},
    );
    expect(decodedCount, 200);
  });

  test('B3: DTO-to-Model conversion + Image URL + sizedImageProvider (500 rich items)', () {
    final rawList = _buildRawBaseItemJsonList(500);
    final dtos = rawList.map(dto.BaseItemDto.fromJson).toList();
    final container = ProviderContainer(
      overrides: [
        serverUrlProvider.overrideWith((ref) => 'https://jellyfin.maktep.example:8096/jellyfin'),
      ],
    );
    addTearDown(container.dispose);

    // Grab a real Ref via a helper provider.
    late Ref capturedRef;
    final refCaptureProvider = Provider<int>((ref) {
      capturedRef = ref;
      return 0;
    });
    container.read(refCaptureProvider);

    const requestSize = ImageRequestSize(width: 300, height: 450);
    int converted = 0;

    measureSync(
      'B3_dto_to_model_and_images_500',
      () {
        final models = <ItemBaseModel>[];
        for (final item in dtos) {
          final m = ItemBaseModel.fromBaseDto(item, capturedRef);
          models.add(m);
          final primary = m.images?.primary;
          if (primary != null) {
            primary.sizedImageProvider(requestSize, BoxFit.cover);
            primary.sizedImageProvider(const ImageRequestSize(width: 600, height: 900), BoxFit.contain);
          }
          // Exercise randomBackDrop + tvPosterLogo + mediaStreams
          m.images?.randomBackDrop;
          m.tvPosterLogo;
        }
        converted = models.length;
      },
      warmup: 2,
      runs: 7,
      extra: {'items': converted},
    );
    expect(converted, 500);
  });

  test('B4: Library grouping, filter equality, sorting & collection helpers (1000 items)', () {
    // Build 1,000 realistic MovieModel items for grouping, filtering & sorting.
    final genrePool = List.generate(25, (i) => 'Genre_$i');
    final tagPool = List.generate(40, (i) => 'Tag_$i');
    final items = List<ItemBaseModel>.generate(1000, (i) {
      return MovieModel(
        id: 'movie-$i',
        name: 'Movie Title ${(i * 37) % 1000}',
        originalTitle: 'Movie Title ${(i * 37) % 1000}',
        sortName: 'movie_title_${(i * 37) % 1000}',
        status: '',
        parentId: 'lib-1',
        playlistId: null,
        images: null,
        childCount: null,
        primaryRatio: 0.67,
        parentImages: null,
        overview: OverviewModel(
          genres: [genrePool[i % 25], genrePool[(i + 7) % 25], genrePool[(i + 13) % 25]],
          tags: [tagPool[i % 40], tagPool[(i + 5) % 40], tagPool[(i + 11) % 40]],
          yearAired: 1980 + (i % 46),
          dateAdded: DateTime(2024, (i % 12) + 1, (i % 28) + 1),
          communityRating: (i % 100) / 10.0,
          criticRating: (i % 100).toDouble(),
          parentalRating: i % 2 == 0 ? 'PG-13' : 'R',
        ),
        userData: const UserData(),
        canDelete: false,
        canDownload: false,
        mediaStreams: MediaStreamsModel(versionStreams: const []),
        premiereDate: DateTime(1980 + (i % 46), 1, 1),
        chapters: const [],
      );
    });

    final largeFilterA = LibraryFilterModel(
      searchQuery: 'matrix',
      genres: {for (var i = 0; i < 100; i++) 'Genre_$i': i % 10 == 0},
      tags: {for (var i = 0; i < 1000; i++) 'Tag_$i': i % 25 == 0},
      studios: {for (var i = 0; i < 1000; i++) Studio(id: 's$i', name: 'Studio $i'): i % 50 == 0},
    );
    final largeFilterB = largeFilterA.copyWith(searchQuery: 'inception');
    final largeFilterEqual = LibraryFilterModel(
      searchQuery: 'matrix',
      genres: Map.of(largeFilterA.genres),
      tags: Map.of(largeFilterA.tags),
      studios: Map.of(largeFilterA.studios),
    );

    final searchModel = LibrarySearchModel(posters: items);
    final bigBoolMap = {for (var i = 0; i < 500; i++) 'key_$i': false};
    final keysToEnable = List.generate(100, (i) => 'key_${i * 3}');
    final listA = List.generate(400, (i) => 'item_$i');
    final listB = List.generate(400, (i) => 'item_${i + 350}');
    final badgeLibs = List.generate(
      40,
      (i) => (
        id: 'lib-$i',
        name: '${String.fromCharCode(65 + (i % 10))}Library $i',
        type: enums.CollectionType.values[i % 5],
      ),
    );
    final episodes = List<EpisodeModel>.generate(
      400,
      (i) => EpisodeModel(
        id: 'ep-$i',
        name: 'Ep $i',
        parentId: 'series-1',
        playlistId: null,
        images: null,
        childCount: null,
        primaryRatio: 1.77,
        parentImages: null,
        season: (i ~/ 20) + 1,
        episode: (i % 20) + 1,
        episodeEnd: null,
        seriesName: 'Series',
        overview: OverviewModel(),
        userData: const UserData(),
        canDelete: false,
        canDownload: false,
        mediaStreams: MediaStreamsModel(versionStreams: const []),
      ),
    );

    // Measure without needing BuildContext for groupByList via an extracted equivalent or testWidgets?
    // We also benchmark groupByList directly inside testWidgets below; here benchmark all pure-Dart operations:
    int sink = 0;
    measureSync(
      'B4_filter_sort_collections_1000',
      () {
        // 1. LibraryFilterModel.== (200 scalar mismatches + 20 equal checks)
        for (var k = 0; k < 200; k++) {
          if (largeFilterA == largeFilterB) sink++;
        }
        for (var k = 0; k < 20; k++) {
          if (largeFilterA == largeFilterEqual) sink++;
        }
        // 2. LibrarySearchModel getters (showPlayButtons / showMusicButtons / showGalleryButtons)
        for (var k = 0; k < 10; k++) {
          if (searchModel.showPlayButtons) sink++;
          if (searchModel.showMusicButtons) sink++;
          if (searchModel.showGalleryButtons) sink++;
        }
        // 3. sortItems on 1,000 items
        final sorted = List<ItemBaseModel>.of(items)
          ..sort((a, b) => sortItems(a, b, SortingOptions.criticRating, SortingOrder.descending));
        sink += sorted.length;
        // 4. MapExtensions.setKeys (500-entry map, 100 keys)
        final updated = bigBoolMap.setKeys(keysToEnable, true);
        sink += updated.length;
        // 5. containsAny (400 x 400)
        for (var k = 0; k < 20; k++) {
          if (listA.containsAny(listB)) sink++;
        }
        // 6. libraryBadges (40 libs x 50)
        for (var k = 0; k < 50; k++) {
          sink += libraryBadges(badgeLibs).length;
        }
        // 7. episodesBySeason (20 seasons, 400 eps x 10)
        for (var k = 0; k < 10; k++) {
          sink += episodes.episodesBySeason.length;
        }
      },
      warmup: 2,
      runs: 7,
      extra: {'sink': sink},
    );
    expect(sink, greaterThan(0));
  });

  testWidgets('B4b: LibraryViews groupByList (1000 items x genres & tags)', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final genrePool = List.generate(25, (i) => 'Genre_$i');
    final tagPool = List.generate(40, (i) => 'Tag_$i');
    final items = List<ItemBaseModel>.generate(1000, (i) {
      return MovieModel(
        id: 'movie-$i',
        name: 'Movie $i',
        originalTitle: 'Movie $i',
        sortName: 'movie_$i',
        status: '',
        parentId: 'lib-1',
        playlistId: null,
        images: null,
        childCount: null,
        primaryRatio: 0.67,
        parentImages: null,
        overview: OverviewModel(
          genres: [genrePool[i % 25], genrePool[(i + 7) % 25], genrePool[(i + 13) % 25]],
          tags: [tagPool[i % 40], tagPool[(i + 5) % 40], tagPool[(i + 11) % 40]],
        ),
        userData: const UserData(),
        canDelete: false,
        canDownload: false,
        mediaStreams: MediaStreamsModel(versionStreams: const []),
        premiereDate: DateTime(2020),
        chapters: const [],
      );
    });

    int groupCount = 0;
    measureSync(
      'B4b_library_groupByList_1000',
      () {
        final byGenre = groupByList(ctx, items, false);
        final byTag = groupByList(ctx, items, true);
        groupCount = byGenre.length + byTag.length;
      },
      warmup: 2,
      runs: 7,
      extra: {'groups': groupCount},
    );
    expect(groupCount, greaterThan(0));
  });

  test('B5: VTT parsing + 2500-cue playback ticks + hot string/date/byte utilities', () {
    final vttSource = _generateVttFile(2500);
    final cues = parseVtt(vttSource);
    expect(cues.length, 2500);
    final l10n = AppLocalizationsFr();
    final sampleDate = DateTime(2026, 6, 15);

    int sink = 0;
    measureSync(
      'B5_vtt_and_hot_utilities',
      () {
        // 1. parseVtt (5x full movie VTT)
        for (var k = 0; k < 5; k++) {
          sink += parseVtt(vttSource).length;
        }
        // 2. vttTextAt across 2,000 monotonic + seek ticks
        for (var t = 0; t < 2000; t++) {
          final pos = Duration(seconds: (t * 3) + 1);
          sink += vttTextAt(cues, pos).length;
        }
        // 3. sanitizeHeaderValue x 5,000
        for (var k = 0; k < 5000; k++) {
          sink += sanitizeHeaderValue('Ciné Maktep Édition Spéciale').length;
        }
        // 4. localizedByteFormat x 3,000
        for (var k = 0; k < 3000; k++) {
          sink += (84 * 1024 * 1024 + k * 1024).localizedByteFormat(l10n)!.length;
          sink += (2 * 1024 * 1024 * 1024 + k * 4096).localizedByteFormat(l10n)!.length;
        }
        // 5. dateInDays x 3,000
        for (var k = 0; k < 3000; k++) {
          sink += sampleDate.dateInDays(l10n)!.length;
        }
        // 6. toUpperCaseSplit + sanitizedFileName x 3,000
        for (var k = 0; k < 3000; k++) {
          sink += 'mySuperLongCamelCasePropertyName'.toUpperCaseSplit().length;
          sink += '/path/to/My:Movie*Name?.mkv'.sanitizedFileName.length;
        }
      },
      warmup: 2,
      runs: 7,
      extra: {'sink': sink},
    );
    expect(sink, greaterThan(0));
  });
}
