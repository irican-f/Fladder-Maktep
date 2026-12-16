import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/reviews/review_model.dart';

/// Where I stand with another user of the server (`State` in `/JellyMaktep/Friends/Search`).
enum FriendState {
  none,
  friend,

  /// I asked; they have not accepted (a discreet decline also stays here).
  sent,

  /// They asked me.
  received;

  static FriendState fromJson(Object? value) =>
      values.firstWhere((state) => state.name == value?.toString().toLowerCase(), orElse: () => none);
}

/// What I can do from a user's row in that state.
enum FriendAction { request, accept, decline, cancel, remove }

List<FriendAction> friendActions(FriendState state) => switch (state) {
  FriendState.none => const [FriendAction.request],
  FriendState.received => const [FriendAction.accept, FriendAction.decline],
  FriendState.sent => const [FriendAction.cancel],
  FriendState.friend => const [FriendAction.remove],
};

/// Another user as the plugin shows them: a friend, a request, a search result or a profile.
class FriendUser {
  final String userId;
  final String name;
  final String? imageTag;

  /// Friends since, or the request's date.
  final DateTime? since;
  final FriendState state;

  /// Profile only: the ratings I can see.
  final int? ratingCount;

  const FriendUser({
    required this.userId,
    required this.name,
    this.imageTag,
    this.since,
    this.state = FriendState.none,
    this.ratingCount,
  });

  /// The plugin writes PascalCase; camelCase is accepted too, like the reviews model.
  factory FriendUser.fromJson(Map<String, dynamic> json, {FriendState? state}) {
    Object? field(String key) => json[key] ?? json['${key[0].toLowerCase()}${key.substring(1)}'];
    return FriendUser(
      userId: field('UserId')?.toString() ?? '',
      name: field('Name')?.toString() ?? '',
      imageTag: field('PrimaryImageTag')?.toString(),
      since: DateTime.tryParse((field('Since') ?? field('FriendsSince'))?.toString() ?? ''),
      state: state ?? FriendState.fromJson(field('State')),
      ratingCount: (field('RatingCount') as num?)?.toInt(),
    );
  }
}

/// `GET /JellyMaktep/Friends`.
class FriendsOverview {
  final List<FriendUser> friends;
  final List<FriendUser> received;
  final List<FriendUser> sent;

  const FriendsOverview({this.friends = const [], this.received = const [], this.sent = const []});

  factory FriendsOverview.fromJson(Object? json) {
    final map = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    List<FriendUser> list(String key, FriendState state) {
      final value = map[key] ?? map[key.toLowerCase()];
      return (value is List ? value : const [])
          .whereType<Map<String, dynamic>>()
          .map((user) => FriendUser.fromJson(user, state: state))
          .toList();
    }

    return FriendsOverview(
      friends: list('Friends', FriendState.friend),
      received: list('Received', FriendState.received),
      sent: list('Sent', FriendState.sent),
    );
  }
}

/// The plugin's sorts of a user's ratings (`/JellyMaktep/Items?reviewsOf=`).
enum RatingsSort {
  theirScore('TheirScore'),
  dateRated('DateRated'),
  sortName('SortName'),
  productionYear('ProductionYear');

  const RatingsSort(this.value);
  final String value;

  /// Best score and newest first; names A-Z.
  bool get descendingByDefault => this != sortName;
}

/// The direction button's words for [sort], as the library names them: best/worst, newest/oldest, A-Z.
String ratingsDirectionLabel(RatingsSort sort, {required bool descending, required AppLocalizations l10n}) =>
    switch (sort) {
      RatingsSort.theirScore => descending ? l10n.sortBestRated : l10n.sortWorstRated,
      RatingsSort.dateRated || RatingsSort.productionYear => descending ? l10n.sortNewest : l10n.sortOldest,
      RatingsSort.sortName => descending ? l10n.sortZtoA : l10n.sortAtoZ,
    };

/// `POST /JellyMaktep/Users/{id}/Reviews/Lookup`: the user's reviews by item id.
Map<String, Review> reviewsByItem(Object? json) => {
  for (final review in (json is List ? json : const []).whereType<Map<String, dynamic>>().map(Review.fromJson))
    if (review.itemId.isNotEmpty) review.itemId: review,
};

/// Search asks the server only from this many characters (the plugin refuses shorter names).
const friendSearchMinLength = 2;
