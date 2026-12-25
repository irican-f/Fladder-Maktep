import 'dart:async';
import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';
import 'package:fladder/models/jellybot/jellybot_add_results.dart';
import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';
import 'package:fladder/models/jellybot/jellybot_problem_details.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/jellybot_additions_provider.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/providers/jellybot_search_provider.dart';
import 'package:fladder/providers/update_notifications_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/services/notification_service.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/html_entities.dart';

part 'jellybot_add_flow_provider.g.dart';

/// Drives the add flow. State is null when no flow is active. The sheet (`AddFlowSheet`) is a thin consumer.
///
/// The entries:
/// - [startGroup] (Ajouter grid): summary confirm (with the season for a series) → preview → (duplicate) → commit.
/// - [startGroup] with a book: summary confirm → one add for every site, without preview.
/// - [start] (an admin's pick in "Autres versions"): extract → (season) → (duplicate) → confirm with the name
///   field → commit, as before.
///
/// keepAlive because the flow is started via `ref.read` before the sheet mounts — with autoDispose the provider
/// would be disposed in that listener gap. Lifecycle is managed manually: `showAddFlowSheet` calls `cancel()` when
/// the sheet closes.
@Riverpod(keepAlive: true)
class JellybotAddFlow extends _$JellybotAddFlow {
  @override
  JellybotAddFlowState? build() => null;

  /// Test hook — lets pure-logic tests seed a state without HTTP.
  @visibleForTesting
  void debugSetState(JellybotAddFlowState? value) => state = value;

  /// The user's Jellyfin token: JellyBot then records them as the one who added.
  String? get _token => ref.read(userProvider)?.credentials.token;

  /// Opens the summary confirm for a grouped search title. Nothing is sent until [confirmGroup].
  void startGroup(AddTitleDto group) {
    final missing = missingSeasonsOf(group);
    state = JellybotAddFlowState(
      item: ProviderSearchItemDto(title: group.title, year: group.year, thumbnailUrl: group.posterUrl),
      category: mediaCategoryOf(group.type),
      step: AddFlowStep.confirming,
      group: group,
      posterUrl: group.posterUrl,
      mediaTitle: group.title,
      selectedSeason: missing.firstOrNull,
    );
  }

  /// The sites that answered since found more of the title of the summary: its new seasons can be picked, and it is added
  /// with the best release of them all. The poster and the season picked stay. Another title never takes its place, and a
  /// book that gets a better name, which its folder takes, shows it.
  void completeGroup(AddTitleDto title) {
    final s = state;
    final shown = s?.group;
    if (s == null || shown == null || s.step != AddFlowStep.confirming || !canCompleteSummary(shown, title)) {
      return;
    }
    state = s.copyWith(
      group: title,
      mediaTitle: title.title,
      posterUrl: s.posterUrl ?? title.posterUrl,
      selectedSeason: s.selectedSeason ?? missingSeasonsOf(title).firstOrNull,
    );
  }

  /// Season chip in the summary confirm. Seasons already on the server cannot be picked.
  void pickSeason(int season) {
    final s = state;
    if (s == null || s.group == null || s.step != AddFlowStep.confirming || seasonOnServer(s.group!, season)) {
      return;
    }
    state = s.copyWith(selectedSeason: season);
  }

  /// "Ajouter" in the summary confirm: previews the chosen release, then commits it. What is added is [shown], what was on
  /// screen when the user said so, even if a site has answered since.
  Future<void> confirmGroup([JellybotAddFlowState? shown]) async {
    if (state?.group == null || state?.step != AddFlowStep.confirming) {
      return;
    }
    final s = shown ?? state!;
    await (isBookTitle(s.group!) ? _addBook(s) : _addGroup(s));
  }

  Future<void> start(ProviderSearchItemDto item, MediaCategory category, {String? posterUrl}) async {
    final snapshot = JellybotAddFlowState(item: item, category: category, posterUrl: posterUrl);
    state = snapshot;
    final api = ref.read(jellybotApiProvider);
    final user = ref.read(userProvider);
    try {
      final response = await api.apiCrawlLinksPost(
        xJellyfinToken: _token,
        body: ExtractMediaRequest(url: item.url, mediaCategory: category, userId: user?.id, userName: user?.name),
      );
      _handlePreviewResponse(response, expected: snapshot);
    } catch (e) {
      if (!identical(state, snapshot)) {
        return;
      }
      log('Add-flow extraction failed', error: e);
      _fail(AddFlowFailure.network, e.toString());
    }
  }

  Future<void> selectSeason(int season) async {
    final s = state;
    if (s == null || s.step != AddFlowStep.seasonSelection) {
      return;
    }
    if (s.group != null) {
      await _addGroup(s.copyWith(selectedSeason: season));
      return;
    }
    final snapshot = s.copyWith(step: AddFlowStep.extracting, selectedSeason: season);
    state = snapshot;
    final api = ref.read(jellybotApiProvider);
    final user = ref.read(userProvider);
    try {
      final response = await api.apiCrawlLinksSelectSeasonPost(
        xJellyfinToken: _token,
        body: SelectSeasonRequest(
          url: s.originalUrl ?? s.item.url,
          season: season,
          userName: user?.name,
          userId: user?.id,
          mediaCategory: s.category,
        ),
      );
      _handlePreviewResponse(response, expected: snapshot);
    } catch (e) {
      if (!identical(state, snapshot)) {
        return;
      }
      log('Add-flow season selection failed', error: e);
      _fail(AddFlowFailure.network, e.toString());
    }
  }

  void continueAfterDuplicate() {
    final s = state;
    if (s == null || s.step != AddFlowStep.duplicateCheck) {
      return;
    }
    if (s.group != null) {
      // The user already said Ajouter in the summary: no second confirm.
      unawaited(_commit(s.copyWith(step: AddFlowStep.committing)));
      return;
    }
    state = s.copyWith(step: AddFlowStep.confirming);
  }

  /// Today's confirm, with the name field (admins' "Autres versions").
  Future<void> confirm(String name) async {
    final s = state;
    if (s == null || s.addToken == null || s.step != AddFlowStep.confirming) {
      return;
    }
    await _commit(
      s.copyWith(step: AddFlowStep.committing, mediaTitle: name),
      editedName: name,
    );
  }

  /// From a failure state, try the same addition again.
  Future<void> retry() async {
    final s = state;
    if (s == null || s.step != AddFlowStep.failure) {
      return;
    }
    if (s.group != null) {
      final again = s.copyWith(failure: null, failureDetail: null, hasRetriedExpiredToken: false);
      await (isBookTitle(s.group!) ? _addBook(again) : _addGroup(again));
      return;
    }
    final keepTitle = s.mediaTitle;
    await start(s.item, s.category, posterUrl: s.posterUrl);
    final after = state;
    if (after != null && keepTitle != null && after.failure == null) {
      state = after.copyWith(mediaTitle: keepTitle);
    }
  }

  void cancel() {
    state = null;
  }

  /// The title was added; the sheet still shows it.
  bool get succeeded => state?.step == AddFlowStep.success;

  /// Follows a book on every site that lists it, in one call.
  Future<void> _addBook(JellybotAddFlowState from) async {
    final group = from.group!;
    final snapshot = from.copyWith(step: AddFlowStep.committing);
    state = snapshot;
    final refs = bookReleaseRefsOf(group);
    if (refs.isEmpty) {
      _fail(AddFlowFailure.extractionFailed, null);
      return;
    }
    try {
      final response = await ref.read(jellybotBookActionsProvider.notifier).add(group, refs);
      if (!identical(state, snapshot)) {
        return;
      }
      final result = response.body;
      if (!response.isSuccessful || result == null) {
        _fail(bookAddFailureFromStatus(response.statusCode), problemDetailFromResponse(response));
        return;
      }
      // JellyBot can follow it under another name: "Overlord (Roman)".
      state = snapshot.copyWith(
        step: AddFlowStep.success,
        bookResult: result,
        mediaTitle: (result.title ?? '').isEmpty ? snapshot.mediaTitle : result.title,
      );
      _askForNotifications();
    } on TimeoutException catch (e) {
      if (identical(state, snapshot)) {
        _fail(AddFlowFailure.timedOut, e.toString());
      }
    } catch (e) {
      if (!identical(state, snapshot)) {
        return;
      }
      log('Add-flow book add failed', error: e);
      _fail(AddFlowFailure.network, e.toString());
    }
  }

  /// The user just asked for something they'll want to hear about: the moment to ask for notifications.
  /// A no-op once granted (or permanently denied).
  void _askForNotifications() {
    if (ref.read(supportsNotificationsProvider)) {
      unawaited(NotificationService.requestPermission());
    }
  }

  /// Preview of the group's release (season-aware), then the duplicate step or the commit.
  Future<void> _addGroup(JellybotAddFlowState from, {bool skipDuplicateCheck = false}) async {
    final group = from.group!;
    final season = from.selectedSeason;
    final releaseRef = releaseRefFor(group, season: season);
    final snapshot = from.copyWith(step: AddFlowStep.committing);
    state = snapshot;
    if (releaseRef == null) {
      _fail(AddFlowFailure.extractionFailed, null);
      return;
    }
    final api = ref.read(jellybotApiProvider);
    try {
      var response = await api.apiCrawlLinksPost(
        xJellyfinToken: _token,
        body: ExtractMediaRequest(releaseRef: releaseRef, mediaCategory: from.category),
      );
      if (!identical(state, snapshot)) {
        return;
      }
      final body = response.body;
      if (response.isSuccessful && body?.requiresSeasonSelection == true) {
        if (season == null) {
          // No season list from the search: ask, as the release page does.
          state = snapshot.copyWith(step: AddFlowStep.seasonSelection, availableSeasons: body?.availableSeasons);
          return;
        }
        response = await api.apiCrawlLinksSelectSeasonPost(
          xJellyfinToken: _token,
          body: SelectSeasonRequest(releaseRef: releaseRef, season: season, mediaCategory: from.category),
        );
        if (!identical(state, snapshot)) {
          return;
        }
      }
      final preview = response.body;
      if (!response.isSuccessful || preview == null || preview.addToken == null) {
        if (response.statusCode == 409) {
          ref.invalidate(addedCrawlLinkUrlsProvider);
        }
        _fail(
          response.isSuccessful ? AddFlowFailure.extractionFailed : addFlowFailureFromStatus(response.statusCode),
          problemDetailFromResponse(response),
        );
        return;
      }
      MediaSearchResultDto? existing;
      if (preview.mediaExistsOnServer == true && preview.existingMedia != null) {
        existing = MediaSearchResultDto.fromJson(preview.existingMedia as Map<String, dynamic>);
      }
      final previewed = snapshot.copyWith(addToken: preview.addToken, existingMedia: existing);
      if (existing != null && !skipDuplicateCheck) {
        state = previewed.copyWith(step: AddFlowStep.duplicateCheck);
        return;
      }
      await _commit(previewed);
    } catch (e) {
      if (!identical(state, snapshot)) {
        return;
      }
      log('Add-flow add failed', error: e);
      _fail(AddFlowFailure.network, e.toString());
    }
  }

  /// confirm-add with the previewed token. [editedName] is the admin's name field (today's flow only).
  Future<void> _commit(JellybotAddFlowState snapshot, {String? editedName}) async {
    state = snapshot;
    final api = ref.read(jellybotApiProvider);
    final name = editedName?.trim();
    try {
      final response = await api.apiCrawlLinksConfirmAddPost(
        xJellyfinToken: _token,
        body: ExtractMediaConfirmationRequest(
          addToken: snapshot.addToken,
          mediaTitle: name == null || name == (snapshot.previewLink?.name ?? '').trim() ? null : name,
          posterUrl: snapshot.posterUrl,
        ),
      );
      if (!identical(state, snapshot)) {
        // Flow was cancelled or restarted for another item while committing.
        return;
      }
      if (response.statusCode == 410 && !snapshot.hasRetriedExpiredToken) {
        // Preview expired — preview again once.
        if (snapshot.group != null) {
          await _addGroup(snapshot.copyWith(hasRetriedExpiredToken: true), skipDuplicateCheck: true);
        } else {
          await _reExtractAfterExpiry(name ?? snapshot.mediaTitle ?? '');
        }
        return;
      }
      if (!response.isSuccessful) {
        if (response.statusCode == 409) {
          ref.invalidate(addedCrawlLinkUrlsProvider);
        }
        _fail(addFlowFailureFromStatus(response.statusCode), problemDetailFromResponse(response));
        return;
      }
      ref.invalidate(addedCrawlLinkUrlsProvider);
      ref.invalidate(jellybotAdditionsProvider);
      state = snapshot.copyWith(step: AddFlowStep.success);
      _askForNotifications();
    } catch (e) {
      if (!identical(state, snapshot)) {
        return;
      }
      log('Add-flow confirm failed', error: e);
      _fail(AddFlowFailure.network, e.toString());
    }
  }

  Future<void> _reExtractAfterExpiry(String name) async {
    final s = state;
    if (s == null) {
      return;
    }
    final snapshot = s.copyWith(step: AddFlowStep.extracting, hasRetriedExpiredToken: true, mediaTitle: name);
    state = snapshot;
    final api = ref.read(jellybotApiProvider);
    final user = ref.read(userProvider);
    try {
      final Response<ExtractMediaResponse> response;
      if (s.selectedSeason != null) {
        response = await api.apiCrawlLinksSelectSeasonPost(
          xJellyfinToken: _token,
          body: SelectSeasonRequest(
            url: s.originalUrl ?? s.item.url,
            season: s.selectedSeason,
            userName: user?.name,
            userId: user?.id,
            mediaCategory: s.category,
          ),
        );
      } else {
        response = await api.apiCrawlLinksPost(
          xJellyfinToken: _token,
          body: ExtractMediaRequest(url: s.item.url, mediaCategory: s.category, userId: user?.id, userName: user?.name),
        );
      }
      _handlePreviewResponse(response, keepTitle: name, skipDuplicateCheck: true, expected: snapshot);
    } catch (e) {
      if (!identical(state, snapshot)) {
        return;
      }
      log('Add-flow re-extraction failed', error: e);
      _fail(AddFlowFailure.network, e.toString());
    }
  }

  void _handlePreviewResponse(
    Response<ExtractMediaResponse> response, {
    required JellybotAddFlowState expected,
    String? keepTitle,
    bool skipDuplicateCheck = false,
  }) {
    final s = state;
    if (s == null || !identical(s, expected)) {
      return; // Flow was cancelled or restarted while the request was in flight.
    }
    if (!response.isSuccessful || response.body == null) {
      if (response.statusCode == 409) {
        ref.invalidate(addedCrawlLinkUrlsProvider);
      }
      _fail(addFlowFailureFromStatus(response.statusCode), problemDetailFromResponse(response));
      return;
    }
    final body = response.body!;
    if (body.requiresSeasonSelection == true && (body.availableSeasons ?? 0) > 0) {
      state = s.copyWith(
        step: AddFlowStep.seasonSelection,
        availableSeasons: body.availableSeasons,
        originalUrl: body.originalUrl ?? s.item.url,
      );
      return;
    }
    CrawlLinkDto? preview;
    if (body.crawlLink != null) {
      preview = CrawlLinkDto.fromJson(body.crawlLink as Map<String, dynamic>);
    }
    MediaSearchResultDto? existing;
    if (body.mediaExistsOnServer == true && body.existingMedia != null) {
      existing = MediaSearchResultDto.fromJson(body.existingMedia as Map<String, dynamic>);
    }
    state = s.copyWith(
      step: (existing != null && !skipDuplicateCheck) ? AddFlowStep.duplicateCheck : AddFlowStep.confirming,
      addToken: body.addToken,
      originalUrl: body.originalUrl ?? s.originalUrl ?? s.item.url,
      previewLink: preview,
      joinsSeries: body.joinsSeries,
      existingMedia: existing,
      // Provider titles can carry HTML entities (l&#039;…); the confirm field and the request name get them decoded.
      mediaTitle:
          keepTitle ??
          preview?.name ??
          switch (body.mediaTitle ?? s.item.title) {
            final String title => decodeHtmlEntities(title),
            null => null,
          },
    );
  }

  void _fail(AddFlowFailure failure, String? detail) {
    final s = state;
    if (s == null) {
      return;
    }
    state = s.copyWith(step: AddFlowStep.failure, failure: failure, failureDetail: detail);
  }
}

/// Grouped search for the Ajouter tab: `POST /api/add/search`, then the titles of the sites that answer later. Null (the
/// empty state) for an empty query or when no JellyBot is configured, so a retry that can never succeed is not offered.
@riverpod
class JellybotAddSearch extends _$JellybotAddSearch {
  /// The search whose answers count: another query, user or screen drops it, and JellyBot stops it when nobody asks.
  Object? _search;

  /// Completes when the app comes back on screen, or when the search is dropped: nothing waits any longer.
  var _back = Completer<void>();

  void _stopWaiting() {
    _back.complete();
    _back = Completer();
  }

  @override
  Future<AddSearchResponseDto?> build(String query, AddSearchTab tab) async {
    final search = _search = Object();
    // An answer sent while the phone slept is lost, and JellyBot keeps it: asked again at once.
    final lifecycle = AppLifecycleListener(onShow: _stopWaiting);
    ref.onDispose(() {
      _search = null;
      lifecycle.dispose();
      _stopWaiting();
    });
    final trimmed = query.trim();
    if (trimmed.length < 2 || !ref.read(hasJellybotProvider)) {
      return null;
    }
    final api = ref.watch(jellybotApiProvider);
    final token = ref.watch(userProvider.select((u) => u?.credentials.token));
    final first = await _askFirst(api, token, trimmed, tab);
    if (addSearchProgressOf(first) == AddSearchProgress.running) {
      // Once this answer is the state.
      unawaited(Future(() => _follow(search, api, token, first)));
    }
    return first;
  }

  Future<void> _follow(Object search, Jellybot api, String? token, AddSearchResponseDto first) async {
    var last = first;
    var failures = 0;
    while (addSearchProgressOf(last) == AddSearchProgress.running) {
      final back = _back.future;
      final isBack = back.then<Response<AddSearchResponseDto>?>((_) => null);
      final response = await Future.any([_askNext(api, token, last), isBack]);
      if (!identical(_search, search)) {
        return;
      }
      if (response != null && response.isSuccessful && response.body != null) {
        failures = 0;
        final isNew = response.body!.revision != last.revision || response.body!.complete == true;
        last = response.body!;
        if (isNew) {
          state = AsyncData(last);
        }
        continue;
      }
      // What was found stays, without an identifier: interrupted.
      final interrupted = last.copyWithWrapped(searchId: const Wrapped.value(null));
      if (response?.statusCode == 404) {
        state = AsyncData(interrupted);
        return;
      }
      if (!identical(back, _back.future)) {
        failures = 0;
        continue;
      }
      if (++failures < FladderConfig.addSearchFailuresAllowed) {
        await back.timeout(FladderConfig.addSearchPause * (1 << (failures - 1)), onTimeout: () {});
      } else {
        state = AsyncData(interrupted);
        await back;
        if (identical(_search, search)) {
          state = AsyncData(last);
        }
      }
      if (!identical(_search, search)) {
        return;
      }
      if (!identical(back, _back.future)) {
        failures = 0;
      }
    }
  }

  Future<Response<AddSearchResponseDto>?> _askNext(Jellybot api, String? token, AddSearchResponseDto last) async {
    try {
      return await api
          .apiAddSearchSearchIdGet(xJellyfinToken: token, searchId: last.searchId, revision: last.revision)
          .timeout(FladderConfig.addSearchPatience);
    } catch (e) {
      log('The rest of the search failed', error: e);
      return null;
    }
  }
}

Future<AddSearchResponseDto> _askFirst(Jellybot api, String? token, String query, AddSearchTab tab) async {
  final response = await api.apiAddSearchPost(
    xJellyfinToken: token,
    // An older JellyBot ignores includeBooks, bookLanguages (it only knows French books) and partial (it answers once).
    body: AddSearchRequest(
      query: query,
      partial: true,
      category: tab.apiValue,
      includeBooks: tab == AddSearchTab.all ? true : null,
      bookLanguages: const {AddSearchTab.all, AddSearchTab.books}.contains(tab)
          ? BookLanguage.values.map((language) => language.code).toList()
          : null,
    ),
  );
  final body = response.body;
  if (!response.isSuccessful || body == null) {
    throw JellybotAddSearchException(response.statusCode);
  }
  return body;
}

class JellybotAddSearchException implements Exception {
  final int statusCode;
  const JellybotAddSearchException(this.statusCode);

  @override
  String toString() => 'JellyBot add search failed ($statusCode)';
}
