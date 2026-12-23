import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/jellybot_additions_provider.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'jellybot_books_provider.g.dart';

/// JellyBot opens one page per site, 25 s at most; past this the answer is not coming.
const _addBookTimeout = Duration(seconds: 45);

/// Whether JellyBot can add books. It has no version to read, so this sends an add with no release: a JellyBot that
/// knows books refuses it with 400 before doing anything, an older one has no such route (404 or 405). Any other
/// answer counts as no. Asked again whenever the access check is.
@Riverpod(keepAlive: true)
Future<bool> jellybotKnowsBooks(Ref ref) async {
  final api = ref.watch(jellybotApiProvider);
  final token = ref.watch(userProvider.select((user) => user?.credentials.token));
  if (!await ref.watch(jellybotCanAddProvider.future)) {
    return false;
  }
  try {
    final response = await api.apiAddBookPost(
      xJellyfinToken: token,
      body: const AddBookRequest(releaseRefs: [], title: ''),
    );
    return response.statusCode == 400;
  } catch (e) {
    log('JellyBot books check failed', error: e);
    return false;
  }
}

/// Following a book series (`POST /api/add/book`) and, for admins, stopping it on one site.
@Riverpod(keepAlive: true)
class JellybotBookActions extends _$JellybotBookActions {
  @override
  void build() {}

  /// Follows [group] on the sites of [releaseRefs]. Throws a TimeoutException when JellyBot does not answer in time;
  /// it may still have added the series.
  Future<Response<AddBookResultDto>> add(AddTitleDto group, List<String> releaseRefs) async {
    try {
      return await ref
          .read(jellybotApiProvider)
          .apiAddBookPost(
            xJellyfinToken: ref.read(userProvider)?.credentials.token,
            body: AddBookRequest(releaseRefs: releaseRefs, title: group.title, posterUrl: group.posterUrl),
          )
          .timeout(_addBookTimeout);
    } finally {
      ref.invalidate(jellybotAdditionsProvider);
    }
  }

  /// Stops following a series on one site; what is on the server stays.
  Future<bool> stop(String crawlLinkId) async {
    final response = await ref.read(jellybotApiProvider).apiCrawlLinksDelete(id: crawlLinkId);
    ref.invalidate(jellybotAdditionsProvider);
    return response.isSuccessful;
  }
}
