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

/// The cards once [fresh] came, the titles of all the sites that answered so far, best first.
///
/// The first [frozen] cards, those the user sees, went past or has the focus on, don't move: they are completed in place, and
/// none comes between them or leaves. The others take JellyBot's order, after them.
List<AddResultCard> mergeAddResults(List<AddResultCard> shown, List<AddTitleDto> fresh, {required int frozen}) {
  final byKey = <String, AddTitleDto>{
    for (final title in fresh)
      for (final key in title.formerKeys ?? const <String>[]) key: title,
    for (final title in fresh) ?title.key: title,
  };
  final placed = <AddTitleDto>{};
  final cards = <AddResultCard>[];
  for (final card in shown.take(frozen)) {
    final title = byKey[card.title.key];
    // Two cards turned out to be one title: the second stays as it was.
    cards.add(title != null && placed.add(title) ? AddResultCard(card.id, title) : card);
  }

  final idOf = Map<AddTitleDto, String>.identity();
  for (final card in shown.skip(frozen)) {
    if (byKey[card.title.key] case final title?) {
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
