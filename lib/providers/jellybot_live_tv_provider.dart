import 'dart:async';
import 'dart:developer';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/live_tv_channels.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/fladder_config.dart';

part 'jellybot_live_tv_provider.g.dart';

/// Every live TV channel of JellyBot, the ones without a link yet included: opening one asks for it, see
/// `LiveTvOpening`. Empty when JellyBot does not answer, which hides Live TV from the navigation.
@riverpod
class JellybotLiveTvChannels extends _$JellybotLiveTvChannels {
  @override
  Future<List<LiveTvChannelDto>> build() async {
    ref.watch(currentJellybotProvider);
    return await _fetchChannels() ?? [];
  }

  /// Null: no answer.
  Future<List<LiveTvChannelDto>?> _fetchChannels() async {
    if (!ref.read(hasJellybotProvider)) return null;
    try {
      final response = await ref
          .read(jellybotApiProvider)
          .apiLiveTvChannelsGet(includeRefreshable: true, xJellyfinToken: ref.read(userProvider)?.credentials.token);
      return response.isSuccessful ? response.body : null;
    } catch (e) {
      log('Live TV channels not loaded', error: e);
      return null;
    }
  }

  /// The channels on screen stay there meanwhile, and when JellyBot does not answer.
  Future<void> refresh() async {
    final channels = await _fetchChannels();
    if (ref.mounted && (channels != null || !state.hasValue)) {
      state = AsyncData(channels ?? []);
    }
  }
}

/// Provider to check if Live TV channels are available.
/// Used to conditionally show/hide Live TV in navigation.
@riverpod
bool hasJellybotLiveTvChannels(Ref ref) {
  return ref.watch(jellybotLiveTvChannelsProvider.select((v) => v.value?.isNotEmpty ?? false));
}

/// Named, sorted and ready to be searched: once per answer of JellyBot.
@riverpod
List<LiveTvEntry> liveTvEntries(Ref ref) =>
    liveTvEntriesOf(ref.watch(jellybotLiveTvChannelsProvider.select((channels) => channels.value)) ?? const []);

/// What the signed-in account chose and watched on this device.
@Riverpod(keepAlive: true)
class LiveTvMemories extends _$LiveTvMemories {
  static const _prefix = 'liveTv_';
  String? _key;

  @override
  LiveTvMemory build() {
    final account = ref.watch(userProvider.select(jellybotAccountOf));
    final key = _key = account == null ? null : '$_prefix${account.server}_${account.id}';
    return key == null
        ? const LiveTvMemory()
        : LiveTvMemory.decode(ref.watch(sharedPreferencesProvider).getString(key));
  }

  void _save(LiveTvMemory memory) {
    state = memory;
    if (_key case final key?) {
      unawaited(ref.read(sharedPreferencesProvider).setString(key, memory.encode()));
    }
  }

  void watched(String id) => _save(state.watched(id, limit: FladderConfig.liveTvRecentChannels));

  void toggleFavourite(String id) => _save(state.toggleFavourite(id));

  /// Null: every language.
  void chooseLanguage(String? language) =>
      _save(state.withFilters(language: language ?? LiveTvMemory.everyLanguage, category: state.category));

  /// Null: every category.
  void chooseCategory(LiveTvChannelCategory? category) =>
      _save(state.withFilters(language: state.language, category: category));

  /// For a search that found nothing among the channels left by the filters.
  void clearFilters() => _save(state.withFilters(language: LiveTvMemory.everyLanguage, category: null));
}

/// The filters in use, and what each can be changed to.
typedef LiveTvFilters = ({
  String? language,
  LiveTvChannelCategory? category,
  List<LiveTvOption<String>> languages,
  List<LiveTvOption<LiveTvChannelCategory>> categories,
});

@riverpod
LiveTvFilters liveTvFilters(Ref ref) {
  final entries = ref.watch(liveTvEntriesProvider);
  final appLanguage = ref.watch(
    clientSettingsProvider.select(
      (settings) => (settings.selectedLocale ?? PlatformDispatcher.instance.locale).languageCode,
    ),
  );
  final (chosenLanguage, chosenCategory) = ref.watch(
    liveTvMemoriesProvider.select((memory) => (memory.language, memory.category)),
  );
  final languages = liveTvLanguagesOf(entries, first: appLanguage);
  final language = LiveTvMemory(language: chosenLanguage).languageAmong(languages, appLanguage: appLanguage);
  final categories = liveTvCategoriesOf(liveTvFiltered(entries, language: language));
  return (
    language: language,
    category: categories.any((option) => option.value == chosenCategory) ? chosenCategory : null,
    languages: languages,
    categories: categories,
  );
}

/// The channels left by the filters, and by [query] on the page. The player lists the same ones, without a search.
@riverpod
List<LiveTvEntry> liveTvListed(Ref ref, [String query = '']) {
  final (language, category) = ref.watch(
    liveTvFiltersProvider.select((filters) => (filters.language, filters.category)),
  );
  return liveTvFiltered(ref.watch(liveTvEntriesProvider), language: language, category: category, query: query);
}

@riverpod
List<LiveTvEntry> liveTvRecent(Ref ref) => liveTvEntriesById(
  ref.watch(liveTvEntriesProvider),
  ref.watch(liveTvMemoriesProvider.select((memory) => memory.recent)),
);

@riverpod
List<LiveTvEntry> liveTvFavourites(Ref ref) => liveTvEntriesById(
  ref.watch(liveTvEntriesProvider),
  ref.watch(liveTvMemoriesProvider.select((memory) => memory.favourites)),
);
