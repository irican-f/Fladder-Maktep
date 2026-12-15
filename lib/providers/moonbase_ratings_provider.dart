import 'dart:convert';
import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/mdb_rating.dart';
import 'package:fladder/providers/api_provider.dart';

part 'moonbase_ratings_provider.g.dart';

/// Ratings from Moonbase (`/Moonfin/MdbList/Ratings`), kept for the session so a poster that scrolls back
/// is not fetched again. No plugin (404), `success: false` or a network error all give an empty list,
/// remembered like any other answer.
@Riverpod(keepAlive: true)
Future<List<MdbRating>> moonbaseRatings(Ref ref, String type, String tmdbId) async {
  try {
    // ponytail: the Jellyfin client's ChopperClient (base URL, auth headers, retries) with a raw GET,
    // not a generated service: one endpoint. Move to a ChopperService if Moonbase calls multiply.
    final client = ref.read(jellyApiProvider).api.client;
    final response = await client.get<String, String>(
      Uri.parse('/Moonfin/MdbList/Ratings'),
      parameters: {'type': type, 'tmdbId': tmdbId},
    );
    final body = response.bodyString;
    if (!response.isSuccessful || body.isEmpty) {
      return const [];
    }
    final json = jsonDecode(body);
    if (json is! Map<String, dynamic> || json['success'] != true) {
      return const [];
    }
    return (json['ratings'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MdbRating.fromJson)
        .toList();
  } catch (e) {
    log('Moonbase ratings unavailable for $type/$tmdbId: $e');
    return const [];
  }
}

/// The item's ratings, or an empty list while loading, without a TMDB id, or without Moonbase data.
List<MdbRating> watchItemRatings(WidgetRef ref, ItemBaseModel item) {
  final key = ratingsKeyOf(item);
  if (key == null) {
    return const [];
  }
  return ref.watch(moonbaseRatingsProvider(key.type, key.tmdbId)).value ?? const [];
}
