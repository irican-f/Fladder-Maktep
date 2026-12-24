import 'package:fladder/jellyfin/jellybot.swagger.dart';

/// A card of the Ajouter grid. Its [id] never changes, whatever the sites add: the card keeps its place, and the focus.
class AddResultCard {
  final String id;
  final AddTitleDto title;
  const AddResultCard(this.id, this.title);
}

/// Where a search stands. A JellyBot that answers in one go says nothing: its answer is complete.
enum AddSearchProgress { running, complete, interrupted }

AddSearchProgress addSearchProgressOf(AddSearchResponseDto? response) => switch (response) {
  AddSearchResponseDto(complete: false, :final searchId) =>
    (searchId ?? '').isEmpty ? AddSearchProgress.interrupted : AddSearchProgress.running,
  _ => AddSearchProgress.complete,
};

final _identified = RegExp(r'^\w+:(tmdb-\w+|anilist):');
final _punctuation = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// Two known identities, or two films of different years. One year apart is one film: release dates differ by country.
bool isAnotherTitle(AddTitleDto a, AddTitleDto b) {
  final (keyA, keyB) = (a.key ?? '', b.key ?? '');
  final (yearA, yearB) = (a.year, b.year);
  return a.type != b.type ||
      (keyA != keyB && _identified.hasMatch(keyA) && _identified.hasMatch(keyB)) ||
      (a.type == AddTitleType.movie && yearA != null && yearB != null && (yearA - yearB).abs() > 1);
}

/// Whether [fresh] may replace [shown] under the eyes of the user, who is about to add it: only a book may get a better name.
bool canCompleteSummary(AddTitleDto shown, AddTitleDto fresh) {
  String plain(String? name) => (name ?? '').toLowerCase().replaceAll(_punctuation, '');
  return !isAnotherTitle(shown, fresh) &&
      (shown.type != AddTitleType.movie || shown.year == null || shown.year == fresh.year) &&
      (shown.type == AddTitleType.book || plain(shown.title) == plain(fresh.title));
}

/// The cards once [fresh] came, the titles of all the sites that answered so far, best first.
///
/// The first [frozen] cards, those the user sees, went past or has the focus on, don't move: they are completed in place, and
/// none comes between them or leaves. The others take JellyBot's order, after them.
List<AddResultCard> mergeAddResults(List<AddResultCard> shown, List<AddTitleDto> fresh, {required int frozen}) {
  final byKey = <String, AddTitleDto>{for (final title in fresh) ?title.key: title};
  // Its own key first. JellyBot gives a former key to one title.
  AddTitleDto? heirOf(AddTitleDto shown) =>
      byKey[shown.key] ??
      fresh
          .where((title) => (title.formerKeys ?? const []).contains(shown.key) && !isAnotherTitle(shown, title))
          .firstOrNull;
  final placed = <AddTitleDto>{};
  final cards = <AddResultCard>[];
  for (final card in shown.take(frozen)) {
    final title = heirOf(card.title);
    // Two cards turned out to be one title: the second stays as it was.
    cards.add(title != null && placed.add(title) ? AddResultCard(card.id, title) : card);
  }

  final idOf = Map<AddTitleDto, String>.identity();
  for (final card in shown.skip(frozen)) {
    if (heirOf(card.title) case final title?) {
      idOf.putIfAbsent(title, () => card.id);
    }
  }
  final ids = cards.map((card) => card.id).toSet();
  for (final (index, title) in fresh.indexed) {
    if (placed.contains(title)) {
      continue;
    }
    var id = idOf[title] ?? title.key ?? '$index';
    while (!ids.add(id)) {
      id = '$id+';
    }
    cards.add(AddResultCard(id, title));
  }
  return cards;
}
