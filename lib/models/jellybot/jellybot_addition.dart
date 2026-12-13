import 'package:fladder/jellyfin/jellybot.swagger.dart';

/// How long a ready addition stays on the Accueil row (spec §5.4: "ready for less than 2 days").
const additionFreshWindow = Duration(days: 2);

enum AdditionStatus { waiting, downloading, ready, problem }

/// What the status line of a Mes ajouts row says (spec §6). The screen turns it into copy.
enum AdditionStatusLabel { waiting, retrying, downloading, ready, readyEpisodes, newEpisode, problem }

/// Plain reason of a problem (spec §6, from `CrawlErrorReason`).
enum AdditionProblemReason { noVersion, repeatedFailures, unknown }

AdditionStatus additionStatusOf(AdditionDto addition) => switch (addition.state) {
  AdditionState.downloading => AdditionStatus.downloading,
  AdditionState.ready => AdditionStatus.ready,
  AdditionState.problem => AdditionStatus.problem,
  _ => AdditionStatus.waiting,
};

bool isSeriesAddition(AdditionDto addition) =>
    addition.type == AddTitleType.series || addition.season != null || addition.episodesTotal != null;

AdditionStatusLabel additionStatusLabelOf(AdditionDto addition) => switch (additionStatusOf(addition)) {
  AdditionStatus.waiting => addition.retrying == true ? AdditionStatusLabel.retrying : AdditionStatusLabel.waiting,
  AdditionStatus.downloading => AdditionStatusLabel.downloading,
  AdditionStatus.problem => AdditionStatusLabel.problem,
  AdditionStatus.ready =>
    addition.newEpisodeDownloading == true
        ? AdditionStatusLabel.newEpisode
        : (isSeriesAddition(addition) && addition.episodesReady != null && addition.episodesTotal != null)
        ? AdditionStatusLabel.readyEpisodes
        : AdditionStatusLabel.ready,
};

/// `problem` is a `CrawlErrorReason2` name; the generated model keeps it untyped.
AdditionProblemReason additionProblemReasonOf(AdditionDto addition) => switch ('${addition.problem ?? ''}') {
  'NoUsableLinks' || 'AllLinksDead' || 'ExtractionFailed' => AdditionProblemReason.noVersion,
  'RepeatedFailures' || 'DownloadFailed' => AdditionProblemReason.repeatedFailures,
  _ => AdditionProblemReason.unknown,
};

/// A bar shows while something downloads: the addition itself, or a new episode of a ready series.
bool additionShowsProgress(AdditionDto addition) =>
    additionStatusOf(addition) == AdditionStatus.downloading || addition.newEpisodeDownloading == true;

bool _readyRecently(AdditionDto addition, DateTime now) {
  final readyAt = addition.readyAt;
  return readyAt != null && now.difference(readyAt) < additionFreshWindow;
}

/// Mes ajouts tab badge: additions not yet ready. A ready series still counts while an episode downloads or one
/// became ready less than 2 days ago.
bool countsInMyAddsBadge(AdditionDto addition, DateTime now) {
  if (additionStatusOf(addition) != AdditionStatus.ready) {
    return true;
  }
  return isSeriesAddition(addition) && (addition.newEpisodeDownloading == true || _readyRecently(addition, now));
}

/// Accueil row "En cours d'ajout": waiting, downloading, in problem, or ready for less than 2 days (a series also
/// while a new episode downloads).
bool showsOnHomeRow(AdditionDto addition, DateTime now) {
  if (additionStatusOf(addition) != AdditionStatus.ready) {
    return true;
  }
  return addition.newEpisodeDownloading == true || _readyRecently(addition, now);
}

/// Retirer: only the author, only while waiting or in problem (spec §5.5). Without "Tous les ajouts" every row is the
/// user's own; with it, the server says which ones are.
bool canRemoveAddition(AdditionDto addition, {required bool showingAll}) {
  final status = additionStatusOf(addition);
  final mine = !showingAll || addition.addedByMe == true;
  return mine && (status == AdditionStatus.waiting || status == AdditionStatus.problem);
}

/// Réessayer: admins, on a row in problem.
bool canRetryAddition(AdditionDto addition, {required bool? isAdministrator}) =>
    isAdministrator == true && additionStatusOf(addition) == AdditionStatus.problem;

/// Lire: a ready addition with its Jellyfin item.
bool canPlayAddition(AdditionDto addition) =>
    additionStatusOf(addition) == AdditionStatus.ready && (addition.jellyfinItemId ?? '').isNotEmpty;

/// "ajouté il y a 5 min" buckets.
sealed class AddedAgo {
  const AddedAgo();
}

class AddedJustNow extends AddedAgo {
  const AddedJustNow();
}

class AddedMinutesAgo extends AddedAgo {
  final int minutes;
  const AddedMinutesAgo(this.minutes);
}

class AddedHoursAgo extends AddedAgo {
  final int hours;
  const AddedHoursAgo(this.hours);
}

class AddedYesterday extends AddedAgo {
  const AddedYesterday();
}

class AddedDaysAgo extends AddedAgo {
  final int days;
  const AddedDaysAgo(this.days);
}

AddedAgo addedAgoOf(DateTime createdAt, DateTime now) {
  final elapsed = now.difference(createdAt);
  if (elapsed.inMinutes < 1) {
    return const AddedJustNow();
  }
  if (elapsed.inHours < 1) {
    return AddedMinutesAgo(elapsed.inMinutes);
  }
  final local = createdAt.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final days = today.difference(day).inDays;
  if (days < 1) {
    return AddedHoursAgo(elapsed.inHours);
  }
  if (days == 1) {
    return const AddedYesterday();
  }
  return AddedDaysAgo(days);
}
