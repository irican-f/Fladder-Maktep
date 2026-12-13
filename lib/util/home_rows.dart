import 'dart:math';

/// [items] minus those whose id is in [ids], order kept.
List<T> withoutIds<T>(List<T> items, Set<String> ids, String Function(T) idOf) =>
    items.where((item) => !ids.contains(idOf(item))).toList();

/// What the Accueil banner shows: the resume items, or the next-up items when nothing is in progress.
List<T> bannerItems<T>(List<T> resume, List<T> nextUp) => resume.isNotEmpty ? resume : nextUp;

/// The top `count * 2` genres by watch count, then [count] of them picked from [seed] so the rows rotate per
/// app opening. Fewer than [count] genres → all of them.
List<String> pickGenres(Map<String, int> watchedGenreCounts, {required int count, required int seed}) {
  final ranked = watchedGenreCounts.keys.toList()
    ..sort((a, b) => watchedGenreCounts[b]!.compareTo(watchedGenreCounts[a]!));
  final pool = ranked.take(count * 2).toList()..shuffle(Random(seed));
  return pool.take(count).toList();
}
