import 'dart:async';
import 'dart:developer';

import 'package:flutter/widgets.dart';

import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/jellybot_additions_provider.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'jellybot_books_provider.g.dart';

/// JellyBot opens one page per site, 25 s at most; past this the answer is not coming.
const _addBookTimeout = Duration(seconds: 45);

/// Whether JellyBot can add books. It has no version to read, so this sends an add with no release: a JellyBot that
/// knows books refuses it with 400 before doing anything, an older one has no such route (404 or 405). Any other
/// answer, or none, is an error that counts as no until [retryKnowsBooks]. Asked again whenever the access check is.
@Riverpod(keepAlive: true, retry: _noRetry)
Future<bool> jellybotKnowsBooks(Ref ref) async {
  final api = ref.watch(jellybotApiProvider);
  final token = ref.watch(userProvider.select((user) => user?.credentials.token));
  // JellyBot was down: asked again when the app comes back.
  var failed = false;
  final lifecycle = AppLifecycleListener(
    onResume: () {
      if (failed) {
        ref.invalidateSelf();
      }
    },
  );
  ref.onDispose(lifecycle.dispose);
  if (!await ref.watch(jellybotCanAddProvider.future)) {
    return false;
  }
  try {
    final response = await api.apiAddBookPost(
      xJellyfinToken: token,
      body: const AddBookRequest(releaseRefs: [], title: ''),
    );
    return switch (response.statusCode) {
      400 => true,
      404 || 405 => false,
      final status => throw JellybotBooksUnknown(status),
    };
  } catch (e) {
    log('JellyBot books check failed', error: e);
    failed = true;
    rethrow;
  }
}

/// No timer: a JellyBot that is down would be asked again and again by an app left open.
Duration? _noRetry(int retryCount, Object error) => null;

/// Asks again after a failure; nothing when JellyBot answered. For the opening of the Ajouter page.
void retryKnowsBooks(WidgetRef ref) {
  if (ref.read(jellybotKnowsBooksProvider).hasError) {
    ref.invalidate(jellybotKnowsBooksProvider);
  }
}

class JellybotBooksUnknown implements Exception {
  final int statusCode;
  const JellybotBooksUnknown(this.statusCode);

  @override
  String toString() => 'JellyBot did not say whether it knows books ($statusCode)';
}

/// The language the books of the Ajouter page are narrowed to, null for all: kept on the device, by account.
@Riverpod(keepAlive: true)
class BookAddLanguage extends _$BookAddLanguage {
  String? _key;

  @override
  BookLanguage? build() {
    final account = ref.watch(userProvider.select(jellybotAccountOf));
    final key = _key = account == null ? null : 'bookAddLanguage_${account.server}_${account.id}';
    return key == null ? null : BookLanguage.fromCode(ref.watch(sharedPreferencesProvider).getString(key));
  }

  void choose(BookLanguage? language) {
    state = language;
    if (_key case final key?) {
      final preferences = ref.read(sharedPreferencesProvider);
      unawaited(language == null ? preferences.remove(key) : preferences.setString(key, language.code));
    }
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
            body: AddBookRequest(
              releaseRefs: releaseRefs,
              title: group.title,
              posterUrl: group.posterUrl,
              language: bookOf(group)?.language,
            ),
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
