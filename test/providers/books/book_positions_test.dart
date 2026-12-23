import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/providers/book_positions_provider.dart';

void main() {
  late SharedPreferences preferences;
  late List<BookPosition> sent;
  late Map<String, ServerPosition?> server;
  late int warnings;
  late int questions;
  bool online = true;
  bool incognito = false;
  String user = 'me';

  BookPositions start() => BookPositions(
    preferences: preferences,
    userId: () => user,
    incognito: () => incognito,
    send: (position) async {
      if (!online) {
        throw Exception('offline');
      }
      sent.add(position);
    },
    onServer: (bookId) async {
      questions++;
      if (!online) {
        throw Exception('offline');
      }
      return server.containsKey(bookId) ? server[bookId] : (lastPlayed: null, played: false);
    },
    onKept: () => warnings++,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    sent = [];
    server = {};
    warnings = 0;
    questions = 0;
    online = true;
    incognito = false;
    user = 'me';
  });

  test('kept while the server is away, told once, sent after a restart with the time it was read', () async {
    online = false;
    final before = start();
    await before.save('a', 10);
    await before.save('a', 20);
    await before.save('b', 5);
    expect(warnings, 1);
    final at = before.kept('a')!.at;

    online = true;
    final after = start();
    expect(after.kept('a')!.ticks, 20);
    await after.flush();
    expect(sent.map((e) => (e.bookId, e.ticks)), [('a', 20), ('b', 5)]);
    expect(sent.first.at, at);
    expect(after.kept('a'), isNull);

    await start().flush();
    expect(sent.length, 2);
    expect(questions, 2);
  });

  test('never over something newer on the server, nor on a book read since', () async {
    online = false;
    final positions = start();
    for (final book in ['newer', 'older', 'read', 'deleted', 'finished']) {
      await positions.save(book, 10, finished: book == 'finished');
    }
    final now = DateTime.now().toUtc();
    server = {
      'newer': (lastPlayed: now.add(const Duration(hours: 1)), played: false),
      'older': (lastPlayed: now.subtract(const Duration(hours: 1)), played: false),
      'read': (lastPlayed: null, played: true),
      'deleted': null,
      'finished': (lastPlayed: now.subtract(const Duration(hours: 1)), played: false),
    };
    online = true;
    await positions.flush();
    expect(sent.map((e) => (e.bookId, e.finished)), [('older', false), ('finished', true)]);
    expect(['newer', 'older', 'read', 'deleted', 'finished'].map(positions.kept).nonNulls, isEmpty);
  });

  test('a save that goes through sends the others, and warns again next time', () async {
    final positions = start();
    online = false;
    await positions.save('a', 10);
    online = true;
    await positions.save('b', 20);
    await positions.flush();
    expect(sent.map((e) => e.bookId), ['b', 'a']);
    online = false;
    await positions.save('b', 30);
    expect(warnings, 2);
  });

  test('only the last of several quick positions is sent', () async {
    final positions = start();
    positions
      ..save('a', 1).ignore()
      ..save('a', 2).ignore();
    await positions.save('a', 3);
    expect(sent.map((e) => e.ticks), [3]);
  });

  test('nothing in incognito, and nothing of another user', () async {
    final positions = start();
    incognito = true;
    await positions.save('a', 10);
    expect(sent, isEmpty);
    expect(positions.kept('a'), isNull);

    incognito = false;
    online = false;
    await positions.save('a', 10);
    online = true;
    user = 'someone else';
    await positions.flush();
    expect(sent, isEmpty);
    expect(positions.kept('a'), isNull);
  });
}
