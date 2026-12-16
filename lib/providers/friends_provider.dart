import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/friends/friends_model.dart';
import 'package:fladder/models/reviews/review_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'friends_provider.g.dart';

/// The JellyMaktep plugin's friends endpoints. Every route lives here and the JSON in friends_model.dart.
// ponytail: raw requests on the Jellyfin ChopperClient, like ReviewsClient.
class FriendsClient {
  final ChopperClient client;
  const FriendsClient(this.client);

  static const _base = '/JellyMaktep/Friends';

  /// My friends and requests; null when the plugin has no friends (404).
  Future<FriendsOverview?> overview() async {
    final response = await client.get<String, String>(Uri.parse(_base));
    if (response.statusCode == 404) {
      return null;
    }
    _check(response);
    return FriendsOverview.fromJson(jsonDecode(response.bodyString));
  }

  /// Users of the server whose name contains [name] (at least [friendSearchMinLength] characters).
  Future<List<FriendUser>> search(String name) async {
    final response = await client.get<String, String>(Uri.parse('$_base/Search'), parameters: {'name': name});
    _check(response);
    final json = jsonDecode(response.bodyString);
    return (json is List ? json : const []).whereType<Map<String, dynamic>>().map(FriendUser.fromJson).toList();
  }

  /// Sends [action]; a request answers with the new state (friend when they had asked me), the others with none.
  Future<FriendState?> act(FriendAction action, String userId) async {
    final requests = '$_base/Requests/$userId';
    final response = switch (action) {
      FriendAction.request => client.post<String, String>(Uri.parse(requests)),
      FriendAction.accept => client.post<String, String>(Uri.parse('$requests/Accept')),
      FriendAction.decline => client.post<String, String>(Uri.parse('$requests/Decline')),
      FriendAction.cancel => client.delete<String, String>(Uri.parse(requests)),
      FriendAction.remove => client.delete<String, String>(Uri.parse('$_base/$userId')),
    };
    final result = await response;
    _check(result);
    return action == FriendAction.request
        ? FriendUser.fromJson(jsonDecode(result.bodyString) as Map<String, dynamic>).state
        : null;
  }

  /// Name, avatar, ratings I can see, friends since; for myself or a friend only.
  Future<FriendUser> profile(String userId) async {
    final response = await client.get<String, String>(Uri.parse('/JellyMaktep/Users/$userId/Profile'));
    _check(response);
    return FriendUser.fromJson(jsonDecode(response.bodyString) as Map<String, dynamic>);
  }

  /// [userId]'s reviews of [itemIds] (one grid page), by item id.
  Future<Map<String, Review>> reviews(String userId, List<String> itemIds) async {
    if (itemIds.isEmpty) {
      return const {};
    }
    final response = await client.post<String, String>(
      Uri.parse('/JellyMaktep/Users/$userId/Reviews/Lookup'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'ItemIds': itemIds}),
    );
    _check(response);
    return reviewsByItem(jsonDecode(response.bodyString));
  }

  void _check(Response response) {
    if (!response.isSuccessful) {
      throw Exception('JellyMaktep friends request failed (${response.statusCode}): ${response.error}');
    }
  }
}

@Riverpod(keepAlive: true)
FriendsClient friendsClient(Ref ref) => FriendsClient(ref.watch(jellyApiProvider).api.client);

/// My friends and requests. It is also the plugin check: null (no plugin, or the server could not answer) hides the
/// Amis entry and the profile. Refreshed after each action with `ref.invalidate(friendsOverviewProvider)`.
@Riverpod(keepAlive: true)
Future<FriendsOverview?> friendsOverview(Ref ref) async {
  ref.watch(userProvider.select((user) => user?.id));
  try {
    return await ref.watch(friendsClientProvider).overview();
  } catch (e) {
    log('JellyMaktep friends unavailable: $e');
    return null;
  }
}

/// The plugin's friends answered: Amis and profiles are shown.
bool watchFriendsAvailable(WidgetRef ref) => ref.watch(friendsOverviewProvider.select((value) => value.value != null));

@riverpod
Future<List<FriendUser>> friendSearch(Ref ref, String name) => ref.watch(friendsClientProvider).search(name);

@riverpod
Future<FriendUser> friendProfile(Ref ref, String userId) {
  ref.watch(friendsOverviewProvider);
  return ref.watch(friendsClientProvider).profile(userId);
}

/// The plugin's `/JellyMaktep/Items` with `reviewsOf=[userId]` and `sortBy=[sort]`: the titles that user rated, as
/// items from my access and played state, filtered (types, genres, IsUnplayed) and paged by the plugin.
@riverpod
JellyService friendRatingsService(Ref ref, String userId, RatingsSort sort) {
  final api = JellyfinOpenApi.create(
    interceptors: [
      JellyRequest(ref),
      _ReviewsOf(userId: userId, sort: sort),
      JellyResponse(ref),
      HttpLoggingInterceptor(level: Level.basic),
    ],
  );
  ref.onDispose(api.client.dispose);
  return JellyService(ref, api);
}

/// Sends `/Items` to `/JellyMaktep/Items` with `reviewsOf` and the plugin's sort; anything else goes through.
class _ReviewsOf implements Interceptor {
  final String userId;
  final RatingsSort sort;
  const _ReviewsOf({required this.userId, required this.sort});

  @override
  FutureOr<Response<BodyType>> intercept<BodyType>(Chain<BodyType> chain) {
    final request = chain.request;
    if (request.uri.path != '/Items') {
      return chain.proceed(request);
    }
    return chain.proceed(
      request.copyWith(
        uri: request.uri.replace(path: '/JellyMaktep/Items'),
        parameters: {...request.parameters, 'reviewsOf': userId, 'sortBy': sort.value},
      ),
    );
  }
}

/// The server's movie and series genres, for the profile's genre filter.
@riverpod
Future<List<String>> ratingGenres(Ref ref) async {
  final response = await ref
      .watch(jellyApiProvider)
      .genresGet(includeItemTypes: const [BaseItemKind.movie, BaseItemKind.series]);
  return [...?response.body?.items?.map((genre) => genre.name).nonNulls];
}
