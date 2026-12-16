import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/providers/anime_markers_provider.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

/// Moonbase's anime pills for one episode: Filler / Mixte / Récap, then VO / VF. Nothing for canon or unknown.
class AnimeBadges extends ConsumerWidget {
  final EpisodeModel episode;
  const AnimeBadges({required this.episode, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seriesId = episode.parentId;
    final marker = seriesId == null
        ? null
        : ref.watch(animeMarkersProvider(seriesId).select((value) => value.value?[markerKey(episode.id)]));
    if (marker == null) return const SizedBox.shrink();
    final l = context.localized;
    final grey = Theme.of(context).colorScheme.outline;
    final pills = <(String, Color)>[
      if (marker.kind == AnimeKind.filler) (l.animeFiller, Colors.orange.shade800),
      if (marker.kind == AnimeKind.mixed) (l.animeMixed, grey),
      if (marker.recap) (l.animeRecap, grey),
      if (marker.audio case final audio?)
        (
          switch (audio) {
            AnimeAudio.subbed => l.animeSubbed,
            AnimeAudio.dubbed => l.animeDubbed,
            AnimeAudio.both => '${l.animeSubbed} · ${l.animeDubbed}',
          },
          Theme.of(context).colorScheme.secondaryContainer,
        ),
    ];
    if (pills.isEmpty) return const SizedBox.shrink();
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold);
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final (label, color) in pills)
          DecoratedBox(
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              child: Text(
                label,
                style: style?.copyWith(
                  color: ThemeData.estimateBrightnessForColor(color) == Brightness.dark ? Colors.white : Colors.black,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "N épisodes masqués · Afficher" under a series list that [watchKeptEpisodes] shortened from [episodes] to [kept].
class HiddenEpisodesNote extends ConsumerWidget {
  final List<EpisodeModel> episodes;
  final List<EpisodeModel> kept;
  final EdgeInsets padding;
  const HiddenEpisodesNote({required this.episodes, required this.kept, this.padding = EdgeInsets.zero, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: padding,
    child: Row(
      children: [
        Text(context.localized.hiddenEpisodes(episodes.length - kept.length)),
        TextButton(
          onPressed: () => ref.read(revealedFillerSeriesProvider.notifier).reveal(episodes.first.parentId!),
          child: Text(context.localized.showHiddenEpisodes),
        ),
      ],
    ),
  );
}

/// The series menu's "Masquer les fillers" switch: only with the plugin and when Moonbase marks a filler or recap.
ItemActionButton? hideFillerAction(BuildContext context, WidgetRef ref, String seriesId) {
  final masked = ref.watch(hiddenFillerSeriesProvider).value;
  final markers = ref.watch(animeMarkersProvider(seriesId)).value;
  if (masked == null || !(markers?.values.any((marker) => marker.hidden) ?? false)) return null;
  final on = masked.contains(markerKey(seriesId));
  return ItemActionButton(
    selected: on,
    icon: Icon(on ? IconsaxPlusBold.eye_slash : IconsaxPlusLinear.eye_slash),
    label: Text(context.localized.hideFillers),
    action: () => ref.read(hiddenFillerSeriesProvider.notifier).toggle(seriesId),
  );
}
