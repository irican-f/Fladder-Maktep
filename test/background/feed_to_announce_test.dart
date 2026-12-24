import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/background/update_notifications_worker.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/notifications/notification_feed.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/jellybot_connection.dart';

void main() {
  const JellybotTokens there = (url: 'https://bot.example', id: null, token: null);
  const JellybotTokens notSet = (url: null, id: null, token: null);
  const ready = FeedItem(id: 'ready', type: FeedItem.jellybotReady);
  const message = FeedItem(id: 'message', type: FeedItem.message);
  final account = CredentialsModel(token: 'token', url: 'http://home', serverId: 'home', deviceId: 'device');
  late SharedPreferences preferences;
  late int asked;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FladderConfig.fromJson({});
    preferences = await SharedPreferences.getInstance();
    asked = 0;
  });

  Future<List<String>?> announced(JellybotAnswer? answer, {List<FeedItem> items = const [ready, message]}) async {
    final page = await feedToAnnounce(FeedPage(items: items, cursor: 'next'), preferences, account, () async {
      asked++;
      return answer;
    });
    return page?.items.map((item) => item.id).toList();
  }

  test('just updated, the plugin never asked: asked now, and nothing is lost', () async {
    expect(await announced((given: there)), ['ready', 'message']);
    expect(await announced(null), isNull, reason: 'no clear answer: the cursor stays');
    expect(await announced((given: notSet)), ['message']);
    expect(await announced((given: null)), ['message'], reason: 'no plugin that knows of JellyBot');
  });

  test('said "none" before: holds when silent, and is asked again', () async {
    await JellybotOfServers(preferences).set(account, notSet);
    expect(await announced(null), ['message']);
    expect(await announced((given: there)), ['ready', 'message']);
  });

  test('nothing to hide, or a JellyBot known: no request', () async {
    expect(await announced(null, items: const [message]), ['message']);
    await JellybotOfServers(preferences).set(account, there);
    expect(await announced(null), ['ready', 'message']);
    expect(asked, 0);
  });
}
