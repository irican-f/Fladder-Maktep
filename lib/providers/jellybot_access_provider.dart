import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'jellybot_access_provider.g.dart';

/// Whether to offer adding, from [jellybotCanAddProvider]'s state: not while it answers for another account or
/// JellyBot address (a dependency changed), but through a refresh, which keeps the last answer.
bool canAddTitles(AsyncValue<bool> access) => !access.isReloading && (access.value ?? false);

/// Whether the current user can add titles with JellyBot (`GET /api/me/access`); false when JellyBot is not
/// configured. When JellyBot can't say (unreachable, or older than this endpoint) adding stays offered: the server
/// refuses it anyway. Refreshed with the dashboard.
@Riverpod(keepAlive: true)
Future<bool> jellybotCanAdd(Ref ref) async {
  final api = ref.watch(jellybotApiProvider);
  final token = ref.watch(userProvider.select((user) => user?.credentials.token));
  if (token == null || configuredJellybotBaseUrl(ref.read(sharedPreferencesProvider)) == null) {
    return false;
  }
  try {
    final response = await api.apiMeAccessGet(xJellyfinToken: token);
    return response.isSuccessful ? response.body?.canAdd ?? true : true;
  } catch (e) {
    log('JellyBot access check failed', error: e);
    return true;
  }
}
