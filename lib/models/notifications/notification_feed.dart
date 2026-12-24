import 'dart:math' show max;

import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/util/book_texts.dart';
import 'package:fladder/util/jellybot_ready_notifications.dart';

/// One row of the JellyMaktep feed (`GET /JellyMaktep/Notifications`, docs/notifications-api.md in jellymaktep).
/// Only `message` rows carry free text; the app writes the others with its own strings ([feedItemText]).
class FeedItem {
  final String id;
  final String type;
  final DateTime? date;
  final bool read;
  final String? itemId;
  final String? seriesId;
  final String? name;
  final String? kind;
  final int? seasonNumber;
  final List<int> episodeNumbers;

  /// `NewBooks`: labels of the tomes and chapters that arrived (`T04`, `Ch 1096`); [count] may be higher.
  final List<String> bookUnits;
  final int? count;
  final String? title;
  final String? body;
  final String? color;
  final String? delivery;
  final String? actionLabel;
  final String? actionUrl;

  /// A message's position in the admin list (0 = top): the lowest shows first among popups and banners.
  final int? order;

  /// `friend.*`: the other user.
  final String? userId;

  const FeedItem({
    required this.id,
    required this.type,
    this.date,
    this.read = false,
    this.itemId,
    this.seriesId,
    this.name,
    this.kind,
    this.seasonNumber,
    this.episodeNumbers = const [],
    this.bookUnits = const [],
    this.count,
    this.title,
    this.body,
    this.color,
    this.delivery,
    this.actionLabel,
    this.actionUrl,
    this.order,
    this.userId,
  });

  static const message = 'message';
  static const jellybotReady = 'jellybot.ready';
  static const libraryNew = 'library.new';
  static const friendRequest = 'friend.request';
  static const friendAccepted = 'friend.accepted';

  bool get isFriend => type == friendRequest || type == friendAccepted;

  bool get isMessage => type == message;

  bool get isBooks => kind == 'NewBooks';

  /// An active admin message marked "popup" that the user has not dismissed yet.
  bool get isUnreadPopup => isMessage && delivery == 'popup' && !read;

  /// An active admin message marked "banner" that the user has not closed yet.
  bool get isUnreadBanner => isMessage && delivery == 'banner' && !read;

  /// The plugin writes PascalCase; camelCase is accepted too, like the reviews model.
  factory FeedItem.fromJson(Map<String, dynamic> json) {
    Object? field(String key) => json[key] ?? json['${key[0].toLowerCase()}${key.substring(1)}'];
    String? text(String key) => field(key)?.toString();
    final data = field('Data');
    String? dataText(String key) => data is Map<String, dynamic> ? data[key]?.toString() : null;
    return FeedItem(
      id: text('Id') ?? '',
      type: text('Type') ?? '',
      date: DateTime.tryParse(text('Date') ?? ''),
      read: field('Read') == true,
      itemId: text('ItemId'),
      seriesId: text('SeriesId'),
      name: text('Name') ?? dataText('UserName'),
      kind: text('Kind'),
      seasonNumber: (field('SeasonNumber') as num?)?.toInt(),
      episodeNumbers: [...?(field('EpisodeNumbers') as List?)?.whereType<num>().map((n) => n.toInt())],
      bookUnits: [...?(field('BookUnits') as List?)?.whereType<String>()],
      count: (field('Count') as num?)?.toInt(),
      title: text('Title'),
      body: text('Body'),
      color: text('Color'),
      delivery: text('Delivery'),
      actionLabel: text('ActionLabel'),
      actionUrl: text('ActionUrl'),
      order: (field('Order') as num?)?.toInt(),
      userId: text('UserId') ?? dataText('UserId'),
    );
  }
}

class FeedPage {
  /// Newest first.
  final List<FeedItem> items;
  final int unreadCount;

  /// The newest entry of the whole feed; null when the feed is empty.
  final String? cursor;

  const FeedPage({this.items = const [], this.unreadCount = 0, this.cursor});

  factory FeedPage.fromJson(Object? json) {
    final map = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    final items = map['Items'] ?? map['items'];
    return FeedPage(
      items: (items is List ? items : const []).whereType<Map<String, dynamic>>().map(FeedItem.fromJson).toList(),
      unreadCount: ((map['UnreadCount'] ?? map['unreadCount']) as num?)?.toInt() ?? 0,
      cursor: (map['Cursor'] ?? map['cursor'])?.toString(),
    );
  }

  /// What is left on a server that has no JellyBot any more.
  FeedPage withoutJellybot() {
    final left = items.where((item) => item.type != FeedItem.jellybotReady).toList();
    final unreadGone = items.where((item) => item.type == FeedItem.jellybotReady && !item.read).length;
    return FeedPage(items: left, unreadCount: max(0, unreadCount - unreadGone), cursor: cursor);
  }
}

/// The two lines shown for [item] (OS notification, inbox row), in the user's language.
({String title, String body}) feedItemText(FeedItem item, AppLocalizations l10n) {
  final name = item.name?.isNotEmpty == true ? item.name! : l10n.unknown;
  return switch (item.type) {
    FeedItem.message => (
      title: item.title?.isNotEmpty == true ? item.title! : l10n.notifications,
      body: item.body ?? '',
    ),
    FeedItem.libraryNew when item.kind == 'Summary' => (title: l10n.notificationNewItems(item.count ?? 0), body: ''),
    FeedItem.libraryNew when item.kind == 'Movie' => (title: name, body: l10n.notificationNewInLibrary),
    FeedItem.libraryNew || FeedItem.jellybotReady when item.isBooks => (
      title: name,
      body: bookUnitsLine(item.bookUnits, l10n, count: item.count),
    ),
    FeedItem.libraryNew || FeedItem.jellybotReady => (title: name, body: jellybotKindLine(_asReady(item), l10n)),
    FeedItem.friendRequest => (title: l10n.notificationFriendRequest(name), body: ''),
    FeedItem.friendAccepted => (title: l10n.notificationFriendAccepted(name), body: ''),
    _ => (title: name, body: ''),
  };
}

/// The same fields as a JellyBot event, so [jellybotKindLine] writes the kind line.
ReadyNotificationDto _asReady(FeedItem item) => ReadyNotificationDto(
  kind: readyNotificationKindNullableFromJson(item.kind),
  seasonNumber: item.seasonNumber,
  episodeNumbers: item.episodeNumbers,
  jellyfinItemId: item.itemId,
  seriesId: item.seriesId,
  title: item.name,
);

/// An admin message's Markdown as one plain line, for previews (inbox row, OS notification): links keep their text,
/// emphasis, code, heading, quote and list marks go, line breaks become spaces.
// ponytail: regex, not a Markdown parser; enough for previews of CommonMark without images.
String markdownPreview(String markdown) => markdown
    .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m[1]!)
    .replaceAll(RegExp(r'^\s{0,3}(#{1,6}\s+|>\s?|[-*+]\s+|\d+[.)]\s+)', multiLine: true), '')
    .replaceAll(RegExp(r'(\*\*|__|~~|[*_`])'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// What a background check announces from [page] and the cursor it stores next. Read rows (seen on another device)
/// are never announced. The first check of an account ([storedCursor] null: the plugin was just found) only
/// announces what arrived after the previous check of the old sources ([since]; null on a fresh install = nothing),
/// so switching to the feed never dumps the history.
({List<FeedItem> items, String? cursor}) newFeedItems(String? storedCursor, FeedPage page, {DateTime? since}) {
  final fresh = page.items.where(
    (item) => !item.read && (storedCursor != null || (since != null && item.date?.isAfter(since) == true)),
  );
  return (items: fresh.toList(), cursor: page.cursor ?? storedCursor);
}

/// The first of [items] by admin list order; on a tie (or no order) the first in feed order, the newest.
FeedItem? _byPriority(Iterable<FeedItem> items) => items.fold<FeedItem?>(
  null,
  (best, item) => best == null || (item.order ?? 1 << 30) < (best.order ?? 1 << 30) ? item : best,
);

/// The popup to show now: the unread "popup" message highest in the admin list, not already shown in this session
/// ([shown], so a popup closed while its "read" call is in flight does not come back).
FeedItem? popupToShow(Iterable<FeedItem> items, Set<String> shown) =>
    _byPriority(items.where((item) => item.isUnreadPopup && !shown.contains(item.id)));

/// The banner for the home page: the unread "banner" message highest in the admin list (the feed only carries
/// active messages). [closed] holds the ids closed in this session, so one does not flash back while its "read"
/// call is in flight.
FeedItem? bannerToShow(Iterable<FeedItem> items, Set<String> closed) =>
    _byPriority(items.where((item) => item.isUnreadBanner && !closed.contains(item.id)));

/// Per-account, per-device feed cursor for the background check, apart from [AccountModel] like
/// [JellybotNotificationStore].
class FeedCursorStore {
  const FeedCursorStore(this.prefs);

  final SharedPreferences prefs;

  static String _key(String accountId, [String field = 'cursor']) => 'jellyMaktepFeed.$accountId.$field';

  /// Null = the feed was never read on this device for the account.
  String? cursor(String accountId) => prefs.getString(_key(accountId));
  Future<void> setCursor(String accountId, String value) => prefs.setString(_key(accountId), value);

  /// The account's server last answered with the JellyMaktep feed (the app or the background check saw it). It turns
  /// the background check on for the account: the feed carries every type and the server applies the user's choices.
  bool present(String accountId) => prefs.getBool(_key(accountId, 'present')) ?? false;

  /// Stores [value]; true when it changed (the caller then re-registers the background task).
  Future<bool> setPresent(String accountId, bool value) async {
    if (present(accountId) == value) {
      return false;
    }
    await prefs.setBool(_key(accountId, 'present'), value);
    return true;
  }
}

/// An admin message as the plugin stores it (`/JellyMaktep/Admin/Messages`). Empty [id] creates on save.
class ServerMessage {
  final String id;
  final String title;
  final String body;
  final String color;
  final String delivery;
  final String audience;
  final List<String> targetUserIds;
  final DateTime? startUtc;
  final DateTime? endUtc;
  final String? actionLabel;
  final String? actionUrl;

  /// The title the button opens in the app; when set the plugin clears [actionUrl].
  final String? itemId;

  /// [itemId]'s name, from the admin list only (null when the item is gone).
  final String? itemName;

  const ServerMessage({
    this.id = '',
    this.title = '',
    this.body = '',
    this.color = 'white',
    this.delivery = 'inbox',
    this.audience = 'all',
    this.targetUserIds = const [],
    this.startUtc,
    this.endUtc,
    this.actionLabel,
    this.actionUrl,
    this.itemId,
    this.itemName,
  });

  static const colors = ['white', 'green', 'blue', 'yellow', 'red'];
  static const deliveries = ['inbox', 'popup', 'banner'];
  static const audiences = ['all', 'users', 'admins'];

  factory ServerMessage.fromJson(Map<String, dynamic> json) {
    Object? field(String key) => json[key] ?? json['${key[0].toLowerCase()}${key.substring(1)}'];
    String? text(String key) => field(key)?.toString();
    return ServerMessage(
      id: text('Id') ?? '',
      title: text('Title') ?? '',
      body: text('Body') ?? '',
      color: text('Color') ?? 'white',
      delivery: text('Delivery') ?? 'inbox',
      audience: text('Audience') ?? 'all',
      targetUserIds: [...?(field('TargetUserIds') as List?)?.map((id) => '$id')],
      startUtc: DateTime.tryParse(text('StartUtc') ?? ''),
      endUtc: DateTime.tryParse(text('EndUtc') ?? ''),
      actionLabel: text('ActionLabel'),
      actionUrl: text('ActionUrl'),
      itemId: text('ItemId'),
      itemName: text('ItemName'),
    );
  }

  Map<String, dynamic> toJson() => {
    'Id': id,
    'Title': title,
    'Body': body,
    'Color': color,
    'Delivery': delivery,
    'Audience': audience,
    'TargetUserIds': audience == 'users' ? targetUserIds : const <String>[],
    'StartUtc': startUtc?.toUtc().toIso8601String(),
    'EndUtc': endUtc?.toUtc().toIso8601String(),
    'ActionLabel': actionLabel,
    'ActionUrl': itemId == null ? actionUrl : null,
    'ItemId': itemId,
  };

  /// As the inbox shows it, for the editor's preview.
  FeedItem get asFeedItem => FeedItem(
    id: id,
    type: FeedItem.message,
    title: title,
    body: body,
    color: color,
    delivery: delivery,
    actionLabel: actionLabel,
    actionUrl: itemId == null ? actionUrl : null,
    itemId: itemId,
  );
}
