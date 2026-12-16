import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/background/update_notifications_worker.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/notifications/notification_feed.dart';

void main() {
  final account = AccountModel(
    name: 'fladder',
    id: 'user1',
    avatar: '',
    lastUsed: DateTime(2026),
    credentials: CredentialsModel(url: 'http://10.0.2.2:8097', token: 't'),
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('no switch, no JellyBot, no plugin: no background check', () async {
    expect(accountWantsUpdateNotifications(account, await SharedPreferences.getInstance()), isFalse);
  });

  test('the JellyMaktep feed turns the background check on, even with the device switch off', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = FeedCursorStore(prefs);
    expect(await store.setPresent(account.id, true), isTrue);
    expect(await store.setPresent(account.id, true), isFalse, reason: 'unchanged: no re-registration');
    expect(accountWantsUpdateNotifications(account, prefs), isTrue);
    expect(accountWantsUpdateNotifications(account.copyWith(id: 'other'), prefs), isFalse);

    await store.setPresent(account.id, false);
    expect(accountWantsUpdateNotifications(account, prefs), isFalse);
    expect(accountWantsUpdateNotifications(account.copyWith(updateNotificationsEnabled: true), prefs), isTrue);
  });
}
