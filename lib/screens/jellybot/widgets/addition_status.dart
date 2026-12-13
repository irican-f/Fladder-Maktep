import 'package:material_ui/material_ui.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_addition.dart';
import 'package:fladder/screens/jellybot/widgets/add_title_poster.dart';
import 'package:fladder/util/localization_helper.dart';

/// "Shōgun · Saison 1" for a series addition, else the title.
String additionTitle(BuildContext context, AdditionDto addition) {
  final title = addition.title ?? '';
  final season = addition.season;
  return season == null ? title : context.localized.jellybotAdditionSeasonTitle(title, season);
}

/// "Film · 2024 · ajouté il y a 5 min"; with "Tous les ajouts" on, "ajouté par Alex" / "ajouté par vous".
String additionMeta(BuildContext context, AdditionDto addition, {required bool showingAll, required DateTime now}) {
  final l10n = context.localized;
  final episodes = addition.episodesTotal;
  final createdAt = addition.createdAt;
  final added = showingAll
      ? (addition.addedByMe == true ? l10n.jellybotAddedByYou : l10n.jellybotAddedBy(addition.addedByName ?? ''))
      : createdAt == null
      ? null
      : switch (addedAgoOf(createdAt, now)) {
          AddedJustNow() => l10n.jellybotAddedJustNow,
          AddedMinutesAgo(:final minutes) => l10n.jellybotAddedMinutesAgo(minutes),
          AddedHoursAgo(:final hours) => l10n.jellybotAddedHoursAgo(hours),
          AddedYesterday() => l10n.jellybotAddedYesterday,
          AddedDaysAgo(:final days) => l10n.jellybotAddedDaysAgo(days),
        };
  return [
    addTitleTypeLabel(context, addition.type),
    if (isSeriesAddition(addition) && episodes != null && episodes > 0)
      l10n.jellybotEpisodeCount(episodes)
    else if (addition.year != null)
      '${addition.year}',
    ?added,
  ].join(' · ');
}

String _eta(BuildContext context, int seconds) {
  final minutes = (seconds / 60).ceil();
  return minutes >= 60
      ? context.localized.jellybotRuntimeHours(minutes ~/ 60, (minutes % 60).toString().padLeft(2, '0'))
      : context.localized.jellybotRuntimeMinutes(minutes);
}

/// The status line. [short] is the Accueil overlay: no time estimate, no problem reason, no episode count.
String additionStatusText(BuildContext context, AdditionDto addition, {bool short = false}) {
  final l10n = context.localized;
  final percent = (addition.progress ?? 0).clamp(0, 100);
  final eta = addition.etaSeconds;
  return switch (additionStatusLabelOf(addition)) {
    AdditionStatusLabel.waiting => l10n.jellybotStatusWaiting,
    AdditionStatusLabel.retrying => l10n.jellybotStatusRetrying,
    AdditionStatusLabel.downloading =>
      !short && eta != null && eta > 0
          ? l10n.jellybotStatusDownloadingEta(percent, _eta(context, eta))
          : l10n.jellybotStatusDownloading(percent),
    AdditionStatusLabel.ready => l10n.jellybotStatusReady,
    AdditionStatusLabel.readyEpisodes =>
      short
          ? l10n.jellybotStatusReady
          : l10n.jellybotStatusReadyEpisodes(addition.episodesReady ?? 0, addition.episodesTotal ?? 0),
    AdditionStatusLabel.newEpisode => l10n.jellybotStatusNewEpisode,
    AdditionStatusLabel.problem =>
      short
          ? l10n.jellybotStatusProblemShort
          : l10n.jellybotStatusProblem(switch (additionProblemReasonOf(addition)) {
              AdditionProblemReason.noVersion => l10n.jellybotProblemNoVersion,
              AdditionProblemReason.repeatedFailures => l10n.jellybotProblemRepeatedFailures,
              AdditionProblemReason.unknown => l10n.jellybotProblemUnknown,
            }),
  };
}

const _readyColor = Color(0xFF9FE0BA);
const _problemColor = Color(0xFFF2A08A);

/// Dot and text colour of the status (mockup MyAdds: accent while downloading, green when ready, coral in problem).
/// [onDark] for text on a darkened poster, whatever the theme.
Color additionStatusColor(BuildContext context, AdditionDto addition, {bool onDark = false}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final dark = onDark || theme.brightness == Brightness.dark;
  if (additionShowsProgress(addition)) {
    return scheme.primary;
  }
  return switch (additionStatusOf(addition)) {
    AdditionStatus.ready => dark ? _readyColor : Colors.green.shade800,
    AdditionStatus.problem => dark ? _problemColor : scheme.error,
    _ => onDark ? Colors.white70 : scheme.onSurfaceVariant,
  };
}

/// Progress 0-1 for the bar.
double additionProgressValue(AdditionDto addition) => (addition.progress ?? 0).clamp(0, 100) / 100;
