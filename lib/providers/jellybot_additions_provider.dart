import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_addition.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'jellybot_additions_provider.g.dart';

/// Mes ajouts (`GET /api/me/additions`): the user's additions, or everyone's with [all]. Empty when JellyBot is not
/// configured; throws [JellybotAdditionsException] when JellyBot does not answer.
@riverpod
Future<List<AdditionDto>> jellybotAdditions(Ref ref, {bool all = false}) async {
  final api = ref.watch(jellybotApiProvider);
  final token = ref.watch(userProvider.select((u) => u?.credentials.token));
  if (token == null || configuredJellybotBaseUrl(ref.read(sharedPreferencesProvider)) == null) {
    return const [];
  }
  final response = await api.apiMeAdditionsGet(all: all, xJellyfinToken: token);
  final body = response.body;
  if (!response.isSuccessful || body == null) {
    throw JellybotAdditionsException(response.statusCode);
  }
  return body;
}

/// The Mes ajouts tab badge: the user's additions not yet ready (series rule in [countsInMyAddsBadge]).
@riverpod
int jellybotMyAddsBadge(Ref ref) {
  final additions = ref.watch(jellybotAdditionsProvider()).value ?? const [];
  final now = DateTime.now();
  return additions.where((addition) => countsInMyAddsBadge(addition, now)).length;
}

/// The Accueil row "En cours d'ajout": empty while loading or when JellyBot is unreachable, so it never holds the
/// home page back.
@riverpod
List<AdditionDto> jellybotHomeAdditions(Ref ref) {
  final additions = ref.watch(jellybotAdditionsProvider()).value ?? const [];
  final now = DateTime.now();
  return additions.where((addition) => showsOnHomeRow(addition, now)).toList();
}

/// "Tous les ajouts" switch, off by default.
@riverpod
class JellybotMyAddsShowAll extends _$JellybotMyAddsShowAll {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

/// Retirer (`DELETE /api/me/additions/{id}`) and, for admins, Réessayer (un-parks the link with the existing admin
/// update). Both refresh the list; both return whether JellyBot accepted.
@riverpod
class JellybotAdditionActions extends _$JellybotAdditionActions {
  @override
  void build() {}

  Future<bool> remove(String id) async {
    final token = ref.read(userProvider)?.credentials.token;
    final response = await ref.read(jellybotApiProvider).apiMeAdditionsIdDelete(id: id, xJellyfinToken: token);
    ref.invalidate(jellybotAdditionsProvider);
    return response.isSuccessful;
  }

  Future<bool> retry(String id) async {
    final response = await ref
        .read(jellybotApiProvider)
        .apiCrawlLinksCrawlLinkIdPut(
          crawlLinkId: id,
          body: const UpdateCrawlLinkRequest(hasError: false, clearLastChecked: true),
        );
    ref.invalidate(jellybotAdditionsProvider);
    return response.isSuccessful;
  }
}

class JellybotAdditionsException implements Exception {
  final int statusCode;
  const JellybotAdditionsException(this.statusCode);

  @override
  String toString() => 'JellyBot additions failed ($statusCode)';
}
