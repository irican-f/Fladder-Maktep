import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/notifications/notification_feed.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/update_notifications_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'notification_feed_provider.g.dart';

/// The JellyMaktep plugin's notification endpoints (`/JellyMaktep/Notifications`). Every route of the bus lives here
/// and in [FeedPage.fromJson], so a contract change is fixed in two places.
// ponytail: raw requests on a Jellyfin ChopperClient, like ReviewsClient; the background worker passes its own.
class NotificationsClient {
  final ChopperClient client;
  const NotificationsClient(this.client);

  static const _base = '/JellyMaktep/Notifications';
  static const _json = {'Content-Type': 'application/json'};

  /// The newest page of my feed, or only what is past [after]; null when the plugin is missing (404).
  Future<FeedPage?> feed({String? after, int limit = 100}) async {
    final response = await client.get<String, String>(
      Uri.parse(_base),
      parameters: {'limit': '$limit', 'after': ?after},
    );
    if (response.statusCode == 404) {
      return null;
    }
    _check(response);
    return FeedPage.fromJson(jsonDecode(response.bodyString));
  }

  /// Marks [ids] read, or everything with [all].
  Future<void> markRead({List<String> ids = const [], bool all = false}) async => _check(
    await client.post<String, String>(
      Uri.parse('$_base/Read'),
      headers: _json,
      body: jsonEncode(all ? {'All': true} : {'Ids': ids}),
    ),
  );

  /// The server's "new in the library" preference for me.
  Future<bool> newMedia() async {
    final response = await client.get<String, String>(Uri.parse('$_base/Prefs'));
    _check(response);
    final json = jsonDecode(response.bodyString);
    return json is Map<String, dynamic> && (json['NewMedia'] ?? json['newMedia']) == true;
  }

  Future<void> setNewMedia(bool value) async => _check(
    await client.put<String, String>(Uri.parse('$_base/Prefs'), headers: _json, body: jsonEncode({'NewMedia': value})),
  );

  static const _admin = '/JellyMaktep/Admin';

  /// Every admin message in display order, scheduled and ended ones included (admins only).
  Future<List<ServerMessage>> messages() async {
    final response = await client.get<String, String>(Uri.parse('$_admin/Messages'));
    _check(response);
    final json = jsonDecode(response.bodyString);
    final items = json is Map<String, dynamic> ? (json['Items'] ?? json['items']) : null;
    return (items is List ? items : const []).whereType<Map<String, dynamic>>().map(ServerMessage.fromJson).toList();
  }

  /// Creates [message] (empty id) or replaces it in place.
  Future<void> saveMessage(ServerMessage message) async => _check(
    await client.post<String, String>(
      Uri.parse('$_admin/Messages'),
      headers: _json,
      body: jsonEncode(message.toJson()),
    ),
  );

  Future<void> orderMessages(List<String> ids) async => _check(
    await client.post<String, String>(
      Uri.parse('$_admin/Messages/Order'),
      headers: _json,
      body: jsonEncode({'Ids': ids}),
    ),
  );

  Future<void> deleteMessage(String id) async =>
      _check(await client.delete<String, String>(Uri.parse('$_admin/Messages/$id')));

  /// A popup to everyone, body only.
  Future<void> broadcast(String text) async => _check(
    await client.post<String, String>(
      Uri.parse('$_admin/Broadcast'),
      headers: _json,
      body: jsonEncode({'Message': text}),
    ),
  );

  void _check(Response response) {
    if (!response.isSuccessful) {
      throw Exception('JellyMaktep notifications request failed (${response.statusCode}): ${response.error}');
    }
  }
}

@Riverpod(keepAlive: true)
NotificationsClient notificationsClient(Ref ref) => NotificationsClient(ref.watch(jellyApiProvider).api.client);

/// My feed's newest page: the inbox, the bell count and the popups. It is also the plugin check: null (no plugin,
/// or the server could not answer) hides the bell and keeps JellyBot's own notifications page.
/// Reloads on the plugin's websocket signal, on a socket reconnect, and after each background check.
@Riverpod(keepAlive: true)
class NotificationFeed extends _$NotificationFeed {
  @override
  Future<FeedPage?> build() async {
    ref.watch(userProvider.select((user) => user?.id));
    final signals = ref.read(jellyMaktepNotificationsSignalProvider).stream.listen((_) => ref.invalidateSelf());
    ref.onDispose(signals.cancel);
    ref.listen(jellyfinWebSocketProvider, (_, next) {
      if (next.value is JellyfinWebSocketReconnected) {
        ref.invalidateSelf();
      }
    });
    ref.listen(notificationsProvider, (_, _) => ref.invalidateSelf());
    try {
      final page = await ref.watch(notificationsClientProvider).feed();
      // The feed decides whether this device runs the background check: (un)register when that changes.
      final accountId = ref.read(userProvider)?.id;
      if (accountId != null &&
          await FeedCursorStore(ref.read(sharedPreferencesProvider)).setPresent(accountId, page != null)) {
        unawaited(ref.read(updateNotificationsProvider).registerBackgroundTask());
      }
      return page;
    } catch (e) {
      log('JellyMaktep notifications unavailable: $e');
      return null;
    }
  }

  /// Marks [ids] (or everything with [all]) read on the server, for every device, then reloads.
  Future<void> markRead({List<String> ids = const [], bool all = false}) async {
    try {
      await ref.read(notificationsClientProvider).markRead(ids: ids, all: all);
    } catch (e) {
      log('JellyMaktep mark read failed: $e');
    }
    ref.invalidateSelf();
  }
}

/// The plugin's notification bus answered: bell, inbox and popups are on.
bool watchNotificationFeedAvailable(WidgetRef ref) =>
    ref.watch(notificationFeedProvider.select((value) => value.value != null));

/// The server's "new in the library" preference, for the settings switch; null without the plugin.
@riverpod
class NewMediaPreference extends _$NewMediaPreference {
  @override
  Future<bool?> build() async {
    if (await ref.watch(notificationFeedProvider.selectAsync((page) => page != null)) == false) {
      return null;
    }
    return ref.read(notificationsClientProvider).newMedia();
  }

  Future<void> set(bool value) async {
    await ref.read(notificationsClientProvider).setNewMedia(value);
    state = AsyncData(value);
  }
}

/// The feed as it is shown: nothing of JellyBot without one.
@riverpod
FeedPage? shownNotificationFeed(Ref ref) {
  final page = ref.watch(notificationFeedProvider).value;
  return ref.watch(hasJellybotProvider) ? page : page?.withoutJellybot();
}
