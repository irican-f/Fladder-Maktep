import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:ui' show IsolateNameServer, Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/last_seen_notifications_model.dart';
import 'package:fladder/models/notification_model.dart';
import 'package:fladder/models/notifications/notification_feed.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/notification_feed_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/seerr/seerr_chopper_service.dart';
import 'package:fladder/seerr/seerr_models.dart';
import 'package:fladder/services/notification_service.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/jellybot_connection.dart';
import 'package:fladder/util/jellybot_ready_notifications.dart';
import 'package:fladder/util/notification_helpers.dart';

const String updateTaskName = 'nl.jknaapen.fladder.update_notifications_check';
const String updateTaskNameDebug = 'nl.jknaapen.fladder.update_notifications_check_debug';
const String updateWorkerPortName = 'fladder_notification_update_worker_port';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    log("Launching background task: $taskName with inputData: $inputData");
    try {
      switch (taskName) {
        case updateTaskName:
          return await performHeadlessUpdateCheck() != null;
        case updateTaskNameDebug:
          return await performHeadlessUpdateCheck(debug: true) != null;
        default:
          log("Unknown task: $taskName");
          return false;
      }
    } catch (e) {
      log("Error executing task '$taskName': $e");
      return false;
    }
  });
}

/// Whether the background check has anything to do for [account]: one of its switches is on, its server has the
/// JellyMaktep feed, or JellyBot notifications apply to it.
bool accountWantsUpdateNotifications(AccountModel account, SharedPreferences prefs) =>
    account.updateNotificationsEnabled ||
    FeedCursorStore(prefs).present(account.id) ||
    account.seerrRequestsEnabled ||
    shouldPollJellybot(
      JellybotNotificationStore(prefs),
      account.id,
      jellybotConfigured: jellybotConnectionFor(prefs, account.credentials) != null,
    );

/// The language of the app: the one [chosen] in its settings, else the device's, else English.
Locale notificationLocale(Locale? chosen, {Locale? device}) {
  final locale = chosen ?? device ?? PlatformDispatcher.instance.locale;
  return AppLocalizations.delegate.isSupported(locale) ? locale : const Locale('en');
}

Future<LastSeenNotificationsModel?>? _runningCheck;

/// Runs one check. A call made while another check runs in this isolate joins it, so the same JellyBot cursor is
/// never read twice (app-open check racing the desktop timer).
@pragma('vm:entry-point')
Future<LastSeenNotificationsModel?> performHeadlessUpdateCheck({
  int limit = 50,
  bool debug = false,
  bool includeHiddenViews = false,
}) {
  return _runningCheck ??= _performHeadlessUpdateCheck(
    limit: limit,
    debug: debug,
    includeHiddenViews: includeHiddenViews,
  ).whenComplete(() => _runningCheck = null);
}

Future<LastSeenNotificationsModel?> _performHeadlessUpdateCheck({
  int limit = 50,
  bool debug = false,
  bool includeHiddenViews = false,
}) async {
  try {
    final currentDate = DateTime.now();
    log("Starting background update check at $currentDate (debug: $debug, includeHiddenViews: $includeHiddenViews)");

    final prefs = await SharedPreferences.getInstance();
    // Another isolate (Workmanager or the app) may have moved the JellyBot cursors since this cache was filled.
    await prefs.reload();
    final sharedHelper = SharedHelper(sharedPreferences: prefs);

    // The background isolate never ran the app's bootstrap: config.json may still name a JellyBot (development).
    try {
      await FladderConfig.loadBundledConfig();
    } catch (e) {
      log('Error loading bundled config for notifications: $e');
    }
    final jellybotStore = JellybotNotificationStore(prefs);

    final accounts = sharedHelper.getAccounts().where((a) => accountWantsUpdateNotifications(a, prefs)).toList();
    if (accounts.isEmpty) return null;

    Locale? chosenLocale;
    try {
      chosenLocale = sharedHelper.clientSettings.selectedLocale;
    } catch (e) {
      log('Error loading client locale for notifications: $e');
    }

    final l10n = await AppLocalizations.delegate.load(notificationLocale(chosenLocale));

    var lastSeenStore = sharedHelper.lastSeenNotifications;

    for (final account in accounts) {
      final baseUrl = account.credentials.url.isNotEmpty
          ? account.credentials.url
          : (account.credentials.localUrl ?? '');
      if (baseUrl.isEmpty && !(account.seerrRequestsEnabled && account.seerrCredentials?.isConfigured == true)) {
        continue;
      }

      try {
        final useHidden = includeHiddenViews || account.includeHiddenViews;

        final lastUpdateCheck = lastSeenStore.updatedAt ?? DateTime.now();

        final List<NotificationModel> accountNotifications = [];

        // With the JellyMaktep plugin, its feed replaces the JellyBot and latest-items sources.
        final feedNotifications = baseUrl.isEmpty
            ? null
            : await _fetchAndNotifyFeedForAccount(account, l10n, baseUrl, prefs, lastSeenStore.updatedAt);
        accountNotifications.addAll(feedNotifications ?? const []);

        // JellyBot runs first so the latest-items batch can drop what it already announced.
        var jellybotIds = const <String>{};
        final jellybot = jellybotConnectionFor(prefs, account.credentials);
        if (feedNotifications == null &&
            jellybot != null &&
            shouldPollJellybot(jellybotStore, account.id, jellybotConfigured: true)) {
          final jellybotEvents = await _fetchAndNotifyJellybotForAccount(account, l10n, jellybot, jellybotStore);
          jellybotIds = jellybotReportedIds(jellybotEvents.map((e) => e.event));
          accountNotifications.addAll(jellybotEvents.map((e) => e.notification));
        }

        if (feedNotifications == null && account.updateNotificationsEnabled) {
          final newNotifications = await _fetchAndNotifyLatestItemsForAccount(
            account,
            l10n,
            limit,
            useHidden,
            debug,
            lastUpdateCheck,
            jellybotIds,
          );
          accountNotifications.addAll(newNotifications);
        }

        if (account.seerrRequestsEnabled && account.seerrCredentials?.isConfigured == true) {
          final seerrNotifications = await _fetchAndNotifySeerrRequestsForAccount(
            account,
            l10n,
            10,
            debug,
            lastUpdateCheck,
          );
          accountNotifications.addAll(seerrNotifications);
        }

        if (accountNotifications.isNotEmpty) {
          lastSeenStore = lastSeenStore.copyWith(
            lastSeen: NotificationHelpers.replaceOrAppendLastSeen(
              lastSeenStore.lastSeen,
              LastSeenModel(userId: account.id, lastNotifications: accountNotifications),
            ),
          );
        }
      } catch (e) {
        log('Error fetching latest items for account ${account.id}: $e');
        continue;
      }
    }

    lastSeenStore = lastSeenStore.copyWith(updatedAt: currentDate);

    await sharedHelper.setLastSeenNotifications(lastSeenStore);

    try {
      final sendPort = IsolateNameServer.lookupPortByName(updateWorkerPortName);
      if (sendPort != null) {
        sendPort.send(jsonEncode(lastSeenStore.toJson()));
      }
    } catch (e) {
      log('Error sending worker update to main isolate: $e');
    }

    log("Background update completed successfully ${lastSeenStore.updatedAt}");
    return lastSeenStore;
  } catch (e) {
    log("Error during background update check: $e");
    return null;
  }
}

Future<List<NotificationModel>> _fetchAndNotifyLatestItemsForAccount(
  AccountModel account,
  AppLocalizations l10n,
  int limit,
  bool includeHiddenViews,
  bool debug,
  DateTime lastUpdateCheck,
  Set<String> jellybotIds,
) async {
  try {
    final baseUrl = account.credentials.url.isNotEmpty ? account.credentials.url : (account.credentials.localUrl ?? '');
    if (baseUrl.isEmpty) return [];

    final fetched = await NotificationHelpers.fetchLatestItems(
      baseUrl,
      account.id,
      account.credentials.token,
      limit,
      includeHiddenViews: includeHiddenViews,
      since: debug ? lastUpdateCheck.subtract(const Duration(days: 3)) : lastUpdateCheck,
    );
    final dtoItems = dropJellybotReported(fetched, jellybotIds);

    final items = dtoItems.map((d) => ItemBaseModel.fromBaseDto(d, null)).toList();
    if (items.isEmpty) return [];

    final newNotifications = NotificationModel.createList(
      items,
      l10n,
      userId: account.id,
      serverId: account.credentials.serverId,
    );

    final serverName = account.credentials.serverName.isNotEmpty
        ? account.credentials.serverName
        : account.credentials.serverId;
    final summaryText = l10n.notificationNewItems(newNotifications.length);

    await NotificationService.showGroupedNotifications(account.id, serverName, newNotifications, summaryText);

    log(
      "Fetched ${items.length} items for account ${account.id} (${account.credentials.serverName}), checking against last seen data",
    );

    return newNotifications;
  } catch (e) {
    log('Error fetching latest items for account ${account.id}: $e');
    return [];
  }
}

/// [page] as [account] may see it. JellyBot's rows are left out only when its server says that there is none, now or the
/// last time; null when it never did. What [ask] says is not kept: the app may be writing the same at this moment.
@visibleForTesting
Future<FeedPage?> feedToAnnounce(
  FeedPage page,
  SharedPreferences prefs,
  CredentialsModel account,
  Future<JellybotAnswer?> Function() ask,
) async {
  final without = page.withoutJellybot();
  if (without.items.length == page.items.length || jellybotConnectionFor(prefs, account) != null) return page;
  final answer = await ask();
  final given = answer == null ? JellybotOfServers(prefs).of(account) : answer.given;
  if (answer == null && given == null) return null;
  return given?.url == null ? without : page;
}

/// Shows the JellyMaktep feed rows past this device's cursor for [account] and moves the cursor; null when the
/// plugin is missing (the old sources run instead). The first contact also carries this device's "new items" switch
/// over to the server's preference (only ever turning it on), and announces only what came after [lastCheck].
Future<List<NotificationModel>?> _fetchAndNotifyFeedForAccount(
  AccountModel account,
  AppLocalizations l10n,
  String baseUrl,
  SharedPreferences prefs,
  DateTime? lastCheck,
) async {
  final api = NotificationHelpers.createJellyfinApi(baseUrl, account.credentials.token);
  try {
    final client = NotificationsClient(api.client);
    final store = FeedCursorStore(prefs);
    final storedCursor = store.cursor(account.id);
    final page = await client.feed(after: storedCursor);
    await store.setPresent(account.id, page != null);
    if (page == null) {
      return null;
    }
    if (storedCursor == null && account.updateNotificationsEnabled) {
      await client.setNewMedia(true);
    }
    final shown = await feedToAnnounce(page, prefs, account.credentials, () => askForJellybot(api.client));
    // Nothing is announced or skipped before it is known: the next check sees the same rows.
    if (shown == null) return const [];
    final result = newFeedItems(storedCursor, shown, since: lastCheck);
    final notifications = [for (final item in result.items) _feedNotification(item, l10n, account)];
    if (notifications.isNotEmpty) {
      final serverName = account.credentials.serverName.isNotEmpty
          ? account.credentials.serverName
          : account.credentials.serverId;
      await NotificationService.showGroupedNotifications(
        '${account.id}_feed',
        serverName,
        notifications,
        l10n.notificationNewItems(notifications.length),
      );
    }
    if (result.cursor != null) {
      await store.setCursor(account.id, result.cursor!);
    }
    return notifications;
  } catch (e) {
    // The plugin answered before or may be there: a failure is retried next check, never a fallback burst.
    log('Error fetching JellyMaktep notifications for account ${account.id}: $e');
    return const [];
  } finally {
    api.client.dispose();
  }
}

/// A feed row as an OS notification: a title opens its details, anything else the inbox.
NotificationModel _feedNotification(FeedItem item, AppLocalizations l10n, AccountModel account) {
  final text = feedItemText(item, l10n);
  final userId = account.id;
  final serverId = account.credentials.serverId;
  return NotificationModel(
    key: 'feed-${item.id}',
    id: item.itemId ?? item.id,
    title: text.title,
    subtitle: text.body.isEmpty ? null : markdownPreview(text.body),
    payLoad: item.itemId != null
        ? NotificationHelpers.buildDetailsDeepLink(item.itemId!, userId: userId, serverId: serverId)
        : NotificationHelpers.buildInboxDeepLink(userId: userId, serverId: serverId),
  );
}

/// Shows the JellyBot "ready to watch" events after this device's cursor for [account] and moves the cursor.
Future<List<({ReadyNotificationDto event, NotificationModel notification})>> _fetchAndNotifyJellybotForAccount(
  AccountModel account,
  AppLocalizations l10n,
  JellybotConnection jellybot,
  JellybotNotificationStore store,
) async {
  final api = createJellybotClient(jellybot, userToken: account.credentials.token);
  try {
    final storedCursor = store.cursor(account.id);
    final response = await api.apiNotificationsGet(
      xJellyfinToken: account.credentials.token,
      afterId: storedCursor,
      limit: jellybotFeedLimit,
      includeBooks: true,
    );
    // Only a real 401 (token not on JellyBot's Jellyfin) silences the account, and only for a while; a 503 or any
    // other failure is just retried next check.
    if (response.statusCode == 401) {
      log('JellyBot rejected the token of account ${account.id}; pausing it for $jellybotUnsupportedRetry');
      await store.markUnsupported(account.id, DateTime.now());
      return [];
    }
    final body = response.body;
    if (!response.isSuccessful || body == null) {
      log('JellyBot notifications failed for account ${account.id}: ${response.statusCode}');
      return [];
    }
    await store.clearUnsupported(account.id);
    await store.setCachedEnabled(account.id, body.enabled ?? true);

    final result = applyJellybotResponse(storedCursor, body);
    final shown = [
      for (final event in result.events)
        if (jellybotNotificationModel(event, l10n, userId: account.id, serverId: account.credentials.serverId)
            case final notification?)
          (event: event, notification: notification),
    ];

    if (shown.isNotEmpty) {
      await NotificationService.showGroupedNotifications(
        '${account.id}_jellybot',
        l10n.jellybot,
        shown.map((e) => e.notification).toList(),
        // "prêts à regarder" does not fit a book.
        shown.any((e) => e.event.kind == ReadyNotificationKind.newbooks)
            ? l10n.notificationNewItems(shown.length)
            : l10n.jellybotReadySummary(shown.length),
      );
    }
    await store.setCursor(account.id, result.cursor);
    return shown;
  } catch (e) {
    log('Error fetching JellyBot notifications for account ${account.id}: $e');
    return [];
  } finally {
    api.client.dispose();
  }
}

Future<List<NotificationModel>> _fetchAndNotifySeerrRequestsForAccount(
  AccountModel account,
  AppLocalizations l10n,
  int limit,
  bool debug,
  DateTime lastUpdateCheck,
) async {
  SeerrChopperService? seerrApi;
  try {
    final seerrCredentials = account.seerrCredentials;
    if (seerrCredentials == null || !seerrCredentials.isConfigured) return [];

    final seerrBase = seerrCredentials.serverUrl.endsWith('/')
        ? seerrCredentials.serverUrl.substring(0, seerrCredentials.serverUrl.length - 1)
        : seerrCredentials.serverUrl;

    seerrApi = NotificationHelpers.createSeerrClient(seerrCredentials);

    final newRequests = await NotificationHelpers.fetchSeerrRequests(
      seerrApi,
      seerrBase,
      lastUpdateCheck,
      debug,
      limit,
      seerrCredentials,
    );

    if (newRequests.isEmpty) return [];

    final List<NotificationModel> seerrNotifications = [];

    for (final request in newRequests) {
      try {
        final tmdbId = request.media?.tmdbId;
        String? title;
        String? image;
        String? payload;

        if (tmdbId != null) {
          final mediaTypeRaw = (request.media?.mediaType ?? '').toLowerCase();
          if (mediaTypeRaw.contains('tv')) {
            final detailsResp = await seerrApi.getTvDetails(tmdbId);
            if (detailsResp.isSuccessful && detailsResp.body != null) {
              final SeerrTvDetails details = detailsResp.body!;
              title = details.name;
              image = details.posterUrl;
              payload = NotificationHelpers.buildSeerrDeepLink(
                'tvshow',
                tmdbId,
                userId: account.id,
                serverId: account.credentials.serverId,
              );
            }
          } else {
            final detailsResp = await seerrApi.getMovieDetails(tmdbId);
            if (detailsResp.isSuccessful && detailsResp.body != null) {
              final SeerrMovieDetails details = detailsResp.body!;
              title = details.title;
              image = details.posterUrl;
              payload = NotificationHelpers.buildSeerrDeepLink(
                'movie',
                tmdbId,
                userId: account.id,
                serverId: account.credentials.serverId,
              );
            }
          }
        }

        final notif = NotificationModel.fromSeerrRequest(
          request,
          l10n,
          title: title,
          image: image,
          detailedPayload: payload,
          userId: account.id,
          serverId: account.credentials.serverId,
        );
        if (notif != null) seerrNotifications.add(notif);
      } catch (e) {
        log('Error fetching Seerr request parent items ${request.id}: $e');
        final fallback = NotificationModel.fromSeerrRequest(
          request,
          l10n,
          userId: account.id,
          serverId: account.credentials.serverId,
        );
        if (fallback != null) seerrNotifications.add(fallback);
      }
    }

    final serverName = seerrCredentials.serverUrl;
    final summaryText = l10n.notificationNewRequests(seerrNotifications.length);

    await NotificationService.showGroupedNotifications(
      '${account.id}_seerr',
      serverName,
      seerrNotifications,
      summaryText,
    );

    return seerrNotifications;
  } catch (e) {
    log('Error fetching Seerr requests for account ${account.id}: $e');
    return [];
  } finally {
    seerrApi?.client.dispose();
  }
}
