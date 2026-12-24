import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

/// A Jellyfin stand-in on a real local socket, in its own isolate so it takes no time from the measured one.
/// Every answer waits for the current latency, which stands for the network round trip plus the server's work.
class FakeJellyfinServer {
  FakeJellyfinServer._(this.url, this._control, this._isolate);

  final String url;
  final SendPort _control;
  final Isolate _isolate;

  static Future<FakeJellyfinServer> start({bool hangs = false}) async {
    final ready = ReceivePort();
    final isolate = await Isolate.spawn(_serve, (ready.sendPort, hangs));
    final (int port, SendPort control) = await ready.first as (int, SendPort);
    return FakeJellyfinServer._('http://127.0.0.1:$port', control, isolate);
  }

  void setLatency(Duration latency) => _control.send(latency);

  /// Paths starting with one of [paths] answer 500 from now on.
  void setFailing(List<String> paths) => _control.send(paths);

  /// Paths containing one of [parts] get no answer at all from now on.
  void setSilent(Set<String> parts) => _control.send(parts);

  /// [path] answers [body] from now on; its Items are cut to the limit the request asks for, as the real server does.
  void setAnswer(String path, Object body) => _control.send((path, body));

  /// The number of requests since the last call.
  Future<int> takeRequestCount() async {
    final reply = ReceivePort();
    _control.send(reply.sendPort);
    return await reply.first as int;
  }

  /// The requests since the last call, path and query.
  Future<List<String>> takeRequests() async {
    final reply = ReceivePort();
    _control.send(('requests', reply.sendPort));
    return await reply.first as List<String>;
  }

  void stop() => _isolate.kill(priority: Isolate.immediate);
}

Future<void> _serve((SendPort, bool) args) async {
  final (ready, hangs) = args;
  var latency = Duration.zero;
  var requests = 0;
  var asked = <String>[];
  var failing = const <String>[];
  var silent = const <String>{};
  final cache = <String, List<int>>{};
  final answers = <String, Object>{};
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final control = ReceivePort()
    ..listen((message) {
      if (message is Duration) latency = message;
      if (message is List<String>) failing = message;
      if (message is Set<String>) silent = message;
      if (message is (String, SendPort)) {
        message.$2.send(asked);
        asked = [];
        requests = 0;
      } else if (message is (String, Object)) {
        answers[message.$1] = message.$2;
      }
      if (message is SendPort) {
        message.send(requests);
        requests = 0;
      }
    });
  ready.send((server.port, control.sendPort));
  await for (final request in server) {
    // An unreachable home address: the connection opens but nothing ever answers.
    if (hangs) continue;
    requests++;
    asked.add(request.uri.toString());
    final path = request.uri.path;
    if (silent.any(path.contains)) continue;
    final wanted = int.tryParse(request.uri.queryParameters['limit'] ?? '');
    final limit = wanted ?? 16;
    final set = answers[path];
    final body = set != null
        ? utf8.encode(jsonEncode(_cut(set, wanted)))
        : cache.putIfAbsent('$path?$limit', () => utf8.encode(jsonEncode(_answer(path, limit))));
    final failed = failing.any(path.startsWith);
    Timer(latency, () {
      if (failed) request.response.statusCode = HttpStatus.internalServerError;
      request.response.headers.set('content-type', 'application/json; charset=utf-8');
      request.response.add(body);
      request.response.close();
    });
  }
}

Object _cut(Object body, int? limit) => switch (body) {
  {'Items': final List<Object?> items} when limit != null => {...body as Map, 'Items': items.take(limit).toList()},
  _ => body,
};

Object? _answer(String path, int limit) => switch (path) {
  '/System/Info/Public' => {'Id': 'server', 'ServerName': 'bench', 'Version': '10.11.0'},
  '/Users/Me' => {'Id': 'user', 'Name': 'bench', 'HasPassword': true, 'HasConfiguredPassword': true},
  '/QuickConnect/Enabled' => true,
  '/System/Configuration' => {'ServerName': 'bench'},
  '/UserViews' => {
    'Items': [
      for (final (id, type) in const [
        ('films', 'movies'),
        ('series', 'tvshows'),
        ('animes', 'tvshows'),
        ('musique', 'music'),
      ])
        {'Id': id, 'Name': id, 'Type': 'CollectionFolder', 'CollectionType': type, 'PlayAccess': 'Full'},
    ],
    'TotalRecordCount': 4,
  },
  '/Movies/Recommendations' => [
    for (var i = 0; i < 2; i++)
      {
        'Items': fakeItems(16, prefix: 'reco$i'),
        'RecommendationType': 'SimilarToRecentlyPlayed',
        'BaselineItemName': 'Film $i',
      },
  ],
  '/Items/Latest' => fakeItems(limit, prefix: 'latest'),
  '/UserItems/Resume' => fakeQuery(limit, prefix: 'resume', type: 'Episode'),
  '/Shows/NextUp' => fakeQuery(limit, prefix: 'next', type: 'Episode'),
  '/Items/Filters2' => {
    'Genres': [],
    'Tags': [for (var i = 0; i < 300; i++) 'tag $i'],
  },
  '/Genres' => _names(30),
  '/Studios' => _names(400),
  '/Years' => _names(80, from: 1945),
  '/Items' => fakeQuery(limit, prefix: 'item'),
  _ when path.endsWith('/Similar') => fakeQuery(limit, prefix: 'similar', type: 'Series'),
  _ when path.endsWith('/SpecialFeatures') => fakeItems(3, prefix: 'bonus', type: 'Video'),
  _ when path.endsWith('/Seasons') => {
    'Items': [
      for (var i = 1; i <= 4; i++)
        {'Id': 'saison$i', 'Name': 'Saison $i', 'Type': 'Season', 'IndexNumber': i, 'SeriesId': 'serie'},
    ],
    'TotalRecordCount': 4,
  },
  _ when path.endsWith('/Episodes') => fakeQuery(48, prefix: 'episode', type: 'Episode'),
  // One item: its id starts with its type, such as Series1.
  _ when RegExp(r'/Items/[A-Z][a-z]+\d+$').hasMatch(path) => {
    ...fakeItems(1, prefix: 'x', type: RegExp(r'([A-Z][a-z]+)\d+$').firstMatch(path)![1]!).single,
    'Id': path.split('/').last,
  },
  _ when path.startsWith('/DisplayPreferences') => {'Id': 'usersettings', 'CustomPrefs': <String, String>{}},
  _ => <String, Object?>{},
};

Map<String, Object?> _names(int count, {int from = 0}) => {
  'Items': [
    for (var i = 0; i < count; i++) {'Id': 'n$i', 'Name': '${from + i}', 'Type': 'Genre'},
  ],
  'TotalRecordCount': count,
};

Map<String, Object?> fakeQuery(int count, {required String prefix, String type = 'Movie'}) => {
  'Items': fakeItems(count, prefix: prefix, type: type),
  'TotalRecordCount': count,
  'StartIndex': 0,
};

/// Items the size of real ones: overview, genres, tags, image tags with blur hashes and user data.
List<Map<String, Object?>> fakeItems(int count, {required String prefix, String type = 'Movie'}) => [
  for (var i = 0; i < count; i++)
    {
      'Name': 'Titre numéro $i',
      'OriginalTitle': 'Original title $i',
      'ServerId': 'server',
      'Id': '$prefix$i'.padRight(32, '0'),
      'DateCreated':
          '2025-${(i % 12 + 1).toString().padLeft(2, '0')}-${(i % 28 + 1).toString().padLeft(2, '0')}T10:00:00.0000000Z',
      'CanDelete': false,
      'CanDownload': true,
      'Overview': 'Un résumé réaliste, avec des accents éàü et assez de texte pour peser son poids. ' * 5,
      'CommunityRating': 5 + (i % 50) / 10,
      'CriticRating': 40 + i % 60,
      'OfficialRating': 'FR-12',
      'ProductionYear': 1950 + i % 75,
      'PremiereDate': '2020-01-01T00:00:00.0000000Z',
      'RunTimeTicks': 72000000000,
      'Type': type,
      'ParentId': 'parent',
      if (type == 'Episode') ...{
        'SeriesId': 'serie$i',
        'SeriesName': 'Série $i',
        'SeasonId': 'saison$i',
        'IndexNumber': i,
        'ParentIndexNumber': 1,
        'SeriesPrimaryImageTag': 'sp$i',
      },
      'Genres': ['Genre ${i % 12}', 'Genre ${i % 7}', 'Genre ${i % 5}'],
      'Tags': [for (var tag = 0; tag < 8; tag++) 'tag ${(i * 7 + tag * 13) % 300}'],
      'ProviderIds': {'Tmdb': '$i', 'Imdb': 'tt$i'},
      'PrimaryImageAspectRatio': 0.6666,
      'UserData': {
        'PlaybackPositionTicks': 0,
        'PlayCount': 0,
        'IsFavorite': false,
        'Played': i.isEven,
        'Key': '$i',
        'ItemId': '$prefix$i',
      },
      'ImageTags': {'Primary': 'p$i', 'Logo': 'l$i', 'Thumb': 't$i'},
      'BackdropImageTags': ['b$i'],
      'ImageBlurHashes': {
        'Primary': {'p$i': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
        'Logo': {'l$i': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
        'Thumb': {'t$i': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
        'Backdrop': {'b$i': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
      },
    },
];
