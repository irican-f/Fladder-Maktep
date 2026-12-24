// ignore_for_file: invalid_annotation_target

import 'package:material_ui/material_ui.dart';

import 'package:freezed_annotation/freezed_annotation.dart';

import 'package:fladder/models/external_list.dart';
import 'package:fladder/models/settings/arguments_model.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';

part 'home_settings_model.freezed.dart';
part 'home_settings_model.g.dart';

@Freezed(copyWith: true)
abstract class HomeSettingsModel with _$HomeSettingsModel {
  const HomeSettingsModel._();

  factory HomeSettingsModel({
    @Default({...LayoutMode.values}) Set<LayoutMode> screenLayouts,
    @Default({...ViewSize.values}) Set<ViewSize> layoutStates,
    @Default(HomeBanner.carousel) HomeBanner homeBanner,
    @Default(HomeCarouselSettings.combined) HomeCarouselSettings carouselSettings,
    @JsonKey(unknownEnumValue: HomeNextUp.separate) @Default(HomeNextUp.separate) HomeNextUp nextUp,

    /// "Livres sur une page à part": the books leave the Accueil for a page of their own.
    @Default(false) bool booksPage,

    /// "Rouvrir sur la dernière page utilisée", Accueil or Livres. Of this device, whoever signs in.
    @Default(false) bool reopenLastPage,
  }) = _HomeSettingsModel;

  static HomeSettingsModel defaultModel() {
    return HomeSettingsModel(homeBanner: leanBackMode ? HomeBanner.tvSliderBanner : HomeBanner.carousel);
  }

  factory HomeSettingsModel.fromJson(Map<String, dynamic> json) => _$HomeSettingsModelFromJson(json);
}

T selectAvailableOrSmaller<T>(T value, Set<T> availableOptions, List<T> allOptions) {
  if (availableOptions.contains(value)) {
    return value;
  }

  int index = allOptions.indexOf(value);

  for (int i = index - 1; i >= 0; i--) {
    if (availableOptions.contains(allOptions[i])) {
      return allOptions[i];
    }
  }

  return availableOptions.first;
}

enum HomeBanner {
  hide,
  carousel,
  banner,
  detailedBanner,
  tvSliderBanner;

  const HomeBanner();

  String label(BuildContext context) => switch (this) {
    HomeBanner.hide => context.localized.hide,
    HomeBanner.carousel => context.localized.homeBannerCarousel,
    HomeBanner.banner => context.localized.homeBannerSlideshow,
    HomeBanner.detailedBanner => context.localized.homeBannerDetailed,
    HomeBanner.tvSliderBanner => context.localized.homeBannerTV,
  };
}

enum HomeCarouselSettings {
  nextUp,
  cont,
  combined;

  const HomeCarouselSettings();

  String label(BuildContext context) => switch (this) {
    HomeCarouselSettings.nextUp => context.localized.nextUp,
    HomeCarouselSettings.cont => context.localized.settingsContinue,
    HomeCarouselSettings.combined => context.localized.combined,
  };
}

enum HomeNextUp {
  nextUp,
  cont,
  combined,
  separate;

  const HomeNextUp();

  String label(BuildContext context) => switch (this) {
    HomeNextUp.nextUp => context.localized.nextUp,
    HomeNextUp.cont => context.localized.settingsContinue,
    HomeNextUp.combined => context.localized.combined,
    HomeNextUp.separate => context.localized.separate,
  };
}

/// Accueil rows, in display order.
enum DashboardSorting {
  nextUp,
  recommendations,
  popular,
  recentlyAdded,
  genres,
  topRated,
  filters,
  liveTV,

  // Ready-made rows from Moonbase lists, off until the user ticks them.
  // MDBList's public dynamic mirror (list 10526); Moonbase's mdblist source takes user + slug, not the id.
  letterboxdTop250(
    ExternalList('mdblist', 'user_list', {'username': 'slugfest201', 'listname': 'letterboxd-top-250'}, true),
  ),
  imdbTop250(ExternalList('imdb', 'imdb_top_250_movies', {}, true)),
  tmdbTrendingWeek(ExternalList('tmdb_chart', 'trending/all/week')),
  netflixFr(ExternalList('tmdb_discover', 'provider_netflix', {'region': 'FR'})),
  primeVideoFr(ExternalList('tmdb_discover', 'provider_prime_video', {'region': 'FR'})),
  disneyPlusFr(ExternalList('tmdb_discover', 'provider_disney_plus', {'region': 'FR'}));

  const DashboardSorting([this.externalList]);

  final ExternalList? externalList;

  /// Built-in sections start shown, external rows hidden.
  bool get enabledByDefault => externalList == null;

  static Map<DashboardSorting, bool> get defaultSorting => {
    for (final sorting in DashboardSorting.values) sorting: sorting.enabledByDefault,
  };

  String label(BuildContext context) => switch (this) {
    DashboardSorting.liveTV => context.localized.liveTV,
    DashboardSorting.nextUp => context.localized.dashboardSectionResume,
    DashboardSorting.recommendations => context.localized.dashboardRecommendations,
    DashboardSorting.popular => context.localized.dashboardPopular,
    DashboardSorting.recentlyAdded => context.localized.recentlyAdded,
    DashboardSorting.genres => context.localized.dashboardGenres,
    DashboardSorting.topRated => context.localized.dashboardTopRated,
    DashboardSorting.filters => context.localized.filter(2),
    DashboardSorting.letterboxdTop250 => context.localized.externalRowLetterboxdTop250,
    DashboardSorting.imdbTop250 => context.localized.externalRowImdbTop250,
    DashboardSorting.tmdbTrendingWeek => context.localized.externalRowTmdbTrendingWeek,
    DashboardSorting.netflixFr => context.localized.externalRowNetflix,
    DashboardSorting.primeVideoFr => context.localized.externalRowPrimeVideo,
    DashboardSorting.disneyPlusFr => context.localized.externalRowDisneyPlus,
  };
}

/// Saved sections in saved order, then any section missing from the save (a new one) in enum order.
List<DashboardSorting> orderedSections(Map<DashboardSorting, bool>? saved) =>
    {...?saved?.keys, ...DashboardSorting.values}.toList();
