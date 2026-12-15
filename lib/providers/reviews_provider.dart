import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/reviews/review_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'reviews_provider.g.dart';

/// The JellyMaktep plugin's review endpoints. Every route and JSON key of the plugin lives in this class and in
/// [Review.fromJson] / [scoresFromJson], so a contract change is fixed here.
// ponytail: raw requests on the Jellyfin ChopperClient (base URL, auth headers), like moonbase_ratings_provider.dart;
// move to the generated client if the plugin's routes are added to the swagger.
class ReviewsClient {
  final ChopperClient client;
  const ReviewsClient(this.client);

  static const _base = '/JellyMaktep/Reviews';
  static const _json = {'Content-Type': 'application/json'};

  /// Every title I rated with its score, ordered by score then title; null when the plugin is missing.
  Future<Map<String, int>?> scores() async {
    final response = await client.get<String, String>(Uri.parse('$_base/Ids'));
    if (!response.isSuccessful) {
      return null;
    }
    return scoresFromJson(jsonDecode(response.bodyString));
  }

  /// My review of [itemId], or null when there is none (404).
  Future<Review?> review(String itemId) async {
    final response = await client.get<String, String>(Uri.parse('$_base/$itemId'));
    if (response.statusCode == 404) {
      return null;
    }
    _check(response);
    return Review.fromJson(jsonDecode(response.bodyString) as Map<String, dynamic>);
  }

  Future<void> save(String itemId, int score, String? comment) async {
    final text = comment?.trim();
    final response = await client.put<String, String>(
      Uri.parse('$_base/$itemId'),
      headers: _json,
      body: jsonEncode({'score': score, if (text != null && text.isNotEmpty) 'comment': text}),
    );
    _check(response);
  }

  Future<void> delete(String itemId) async => _check(await client.delete<String, String>(Uri.parse('$_base/$itemId')));

  /// My reviews, newest first or best first.
  Future<List<Review>> list(ReviewOrder order, {int startIndex = 0, int limit = 500}) async {
    final response = await client.get<String, String>(
      Uri.parse(_base),
      parameters: {'order': order.name, 'startIndex': '$startIndex', 'limit': '$limit'},
    );
    _check(response);
    final json = jsonDecode(response.bodyString);
    final items = json is Map<String, dynamic> ? (json['items'] ?? json['Items']) : null;
    return (items is List ? items : const []).whereType<Map<String, dynamic>>().map(Review.fromJson).toList();
  }

  void _check(Response response) {
    if (!response.isSuccessful) {
      throw Exception('JellyMaktep reviews request failed (${response.statusCode}): ${response.error}');
    }
  }
}

enum ReviewOrder { recent, score }

@Riverpod(keepAlive: true)
ReviewsClient reviewsClient(Ref ref) => ReviewsClient(ref.watch(jellyApiProvider).api.client);

/// My scores by item id, in the plugin's order (score, then title). Asked once per session and user: it is also
/// the plugin check, so null (no plugin, or the server could not answer) hides every review control.
/// Refreshed after each save or delete with `ref.invalidate(myScoresProvider)`; the old map stays while it loads.
@Riverpod(keepAlive: true)
Future<Map<String, int>?> myScores(Ref ref) async {
  ref.watch(userProvider.select((user) => user?.id));
  try {
    return await ref.watch(reviewsClientProvider).scores();
  } catch (e) {
    log('JellyMaktep reviews unavailable: $e');
    return null;
  }
}

/// The JellyMaktep plugin answered: review controls are shown.
bool watchReviewsAvailable(WidgetRef ref) => ref.watch(myScoresProvider.select((value) => value.value != null));

/// My score for [item], or null when it is not rated (or the plugin is missing).
int? watchMyScore(WidgetRef ref, ItemBaseModel item) =>
    ref.watch(myScoresProvider.select((value) => value.value?[item.id]));

/// My review of one title, for the details sheet.
@riverpod
Future<Review?> myReview(Ref ref, String itemId) => ref.watch(reviewsClientProvider).review(itemId);

/// The plugin's `/JellyMaktep/Items` as a [JellyService]: Jellyfin's `/Items` query, parameters and parsing, plus
/// `reviewFilter` ([rated] true: rated only, false: not rated only) and, with [byScore], `sortBy=MyScore` (rated by
/// score, then unrated by name). Paged and sorted server-side.
@Riverpod(keepAlive: true)
JellyService reviewItemsService(Ref ref, bool? rated, bool byScore) {
  final api = JellyfinOpenApi.create(
    interceptors: [
      JellyRequest(ref),
      _PluginItems(rated: rated, byScore: byScore),
      JellyResponse(ref),
      HttpLoggingInterceptor(level: Level.basic),
    ],
  );
  ref.onDispose(api.client.dispose);
  return JellyService(ref, api);
}

/// Sends `/Items` to `/JellyMaktep/Items` with the review parameters; any other request goes through untouched.
class _PluginItems implements Interceptor {
  final bool? rated;
  final bool byScore;
  const _PluginItems({required this.rated, required this.byScore});

  @override
  FutureOr<Response<BodyType>> intercept<BodyType>(Chain<BodyType> chain) {
    final request = chain.request;
    if (request.uri.path != '/Items') {
      return chain.proceed(request);
    }
    return chain.proceed(
      request.copyWith(
        uri: request.uri.replace(path: '/JellyMaktep/Items'),
        parameters: {
          ...request.parameters,
          if (rated != null) 'reviewFilter': rated! ? 'rated' : 'unrated',
          if (byScore) 'sortBy': 'MyScore',
        },
      ),
    );
  }
}

/// "Mes critiques": my reviews with their titles, in the plugin's order. Titles that Jellyfin no longer returns
/// are left out.
@riverpod
Future<List<({Review review, ItemBaseModel item})>> myReviewList(Ref ref, ReviewOrder order) async {
  ref.watch(myScoresProvider);
  final reviews = await ref.watch(reviewsClientProvider).list(order);
  final page = await ref
      .read(reviewItemsServiceProvider(true, false))
      .itemsGet(recursive: true, includeItemTypes: const [BaseItemKind.movie, BaseItemKind.series]);
  final items = {for (final item in page.body?.items ?? const <ItemBaseModel>[]) item.id: item};
  return [
    for (final review in reviews)
      if (items[review.itemId] case final item?) (review: review, item: item),
  ];
}
