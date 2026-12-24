import 'dart:convert';
import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/external_list.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'external_list_provider.g.dart';

/// Moonbase's `/Moonfin/Ping`: which list sources the server has a key for, or null without Moonbase. Asked once per
/// session and user; it hides the external rows' catalogue.
// ponytail: raw requests on the Jellyfin ChopperClient, like moonbase_ratings_provider.dart.
@Riverpod(keepAlive: true)
Future<({bool mdblist, bool tmdb})?> moonbaseSources(Ref ref) async {
  ref.watch(userProvider.select((user) => user?.id));
  try {
    final response = await ref.read(jellyApiProvider).api.client.get<String, String>(Uri.parse('/Moonfin/Ping'));
    final json = response.isSuccessful ? jsonDecode(response.bodyString) : null;
    if (json is! Map<String, dynamic> || json['installed'] != true) {
      return null;
    }
    return (mdblist: json['mdblistAvailable'] == true, tmdb: json['tmdbAvailable'] == true);
  } catch (e) {
    log('Moonbase unavailable: $e');
    return null;
  }
}

/// Whether [section] can be offered: a built-in section always, an external row when Moonbase has its source's key.
bool watchSectionOffered(WidgetRef ref, DashboardSorting section) {
  final list = section.externalList;
  if (list == null) {
    // What is popular is JellyBot's to say.
    return section != DashboardSorting.popular || ref.watch(hasJellybotProvider);
  }
  final sources = ref.watch(moonbaseSourcesProvider).value;
  return sources != null && (list.mdblist ? sources.mdblist : sources.tmdb);
}

/// The whole list in list order, each title with its Jellyfin item: one Moonbase call (cached 24 h there), then one
/// `POST /JellyMaktep/Library/Lookup` for every title. Without the lookup plugin every title shows absent. Throws when
/// Moonbase cannot give the list, so the row hides.
@Riverpod(keepAlive: true)
Future<List<ExternalEntry>> externalList(Ref ref, DashboardSorting section) async {
  ref.watch(userProvider.select((user) => user?.id));
  final list = section.externalList!;
  final client = ref.read(jellyApiProvider).api.client;
  final response = await client.get<String, String>(
    Uri.parse('/Moonfin/CustomRows/Items'),
    parameters: {'source': list.source, 'type': list.type, 'params': jsonEncode(list.params), 'language': 'fr'},
  );
  final json = response.isSuccessful ? jsonDecode(response.bodyString) : null;
  if (json is! Map<String, dynamic> || json['success'] != true) {
    throw Exception('Moonbase list ${list.source}/${list.type} failed (${response.statusCode}): ${json ?? ''}');
  }
  final items = (json['items'] as List<dynamic>? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(ExternalListItem.fromJson)
      .toList();
  if (items.isEmpty) {
    return const [];
  }
  Object? lookup;
  try {
    final answer = await client.post<String, String>(
      Uri.parse('/JellyMaktep/Library/Lookup'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'Items': items.map((item) => item.toLookupJson()).toList()}),
    );
    lookup = answer.isSuccessful ? jsonDecode(answer.bodyString) : null;
  } catch (e) {
    log('JellyMaktep library lookup unavailable: $e');
  }
  return entriesFromLookup(items, lookup);
}
