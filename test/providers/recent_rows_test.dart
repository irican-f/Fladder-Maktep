import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' show BaseItemKind;
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';

class _User extends User {
  @override
  AccountModel? build() => AccountModel(
    name: 'me',
    id: 'me',
    avatar: '',
    lastUsed: DateTime(2026),
    credentials: CredentialsModel.createNewCredentials().copyWith(token: 'token', url: 'http://server'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late HttpServer server;
  late ProviderContainer container;
  late List<Uri> asked;

  /// What the books library answers.
  late int booksStatus;
  late Duration booksDelay;

  setUp(() async {
    asked = [];
    booksStatus = 200;
    booksDelay = Duration.zero;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      asked.add(request.uri);
      final response = request.response..headers.contentType = ContentType.json;
      Map<String, dynamic> item(String id, String type) => {'Id': id, 'Name': id, 'Type': type};
      switch (request.uri.path.split('/').last) {
        case 'UserViews' || 'Views':
          response.write(
            jsonEncode({
              'Items': [
                {...item('films', 'CollectionFolder'), 'CollectionType': 'movies'},
                {...item('books', 'CollectionFolder'), 'CollectionType': 'books'},
              ],
            }),
          );
        case 'Latest':
          response.write(jsonEncode([item('film', 'Movie')]));
        default:
          await Future<void>.delayed(booksDelay);
          response.statusCode = booksStatus;
          response.write(
            jsonEncode({
              'Items': [
                {...item('book', 'Book'), 'DateCreated': '2026-12-20T10:00:00.000Z', 'Path': '/books/book.cbz'},
              ],
              'TotalRecordCount': 1,
            }),
          );
      }
      await response.close();
    });
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        userProvider.overrideWith(_User.new),
        offlineStateProvider.overrideWithValue(false),
        serverUrlProvider.overrideWith((ref) => 'http://127.0.0.1:${server.port}'),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await server.close(force: true);
  });

  List<String> row(String id) =>
      container.read(viewsProvider).views.firstWhere((view) => view.id == id).recentlyAdded.map((e) => e.id).toList();

  test('a books library in error leaves the other rows alone, and keeps its own', () async {
    final views = container.read(viewsProvider.notifier);
    await views.fetchViews();
    await views.fetchRecentlyAdded();
    expect((row('films'), row('books')).toString(), '([film], [book])');

    views.removeRecentlyAddedItems({'film'});
    booksStatus = 500;
    await views.fetchRecentlyAdded();
    expect((row('films'), row('books')).toString(), '([film], [book])');
  });

  test('the films do not wait for the books', () async {
    final views = container.read(viewsProvider.notifier);
    await views.fetchViews();
    await views.fetchRecentlyAdded();
    views.removeRecentlyAddedItems({'film', 'book'});
    booksDelay = const Duration(seconds: 1);
    final all = views.fetchRecentlyAdded();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(row('films'), ['film']);
    expect(row('books'), isEmpty);
    await all;
    expect(row('books'), ['book']);
  });

  test('a list that can hold no book is asked for as before', () async {
    final api = container.read(jellyApiProvider);
    await api.itemsGet(includeItemTypes: [BaseItemKind.movie]);
    await api.itemsGet(includeItemTypes: [BaseItemKind.book]);
    expect([for (final uri in asked) '${uri.queryParametersAll['fields']}'.contains('Path')], [false, true]);
  });
}
