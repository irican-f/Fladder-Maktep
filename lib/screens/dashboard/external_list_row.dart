import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/external_list.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/external_list_provider.dart';
import 'package:fladder/providers/image_provider.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/jellybot_additions_provider.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/jellybot_tab_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/jellybot/widgets/add_title_poster.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/horizontal_list.dart';

/// How many titles of a list the Accueil row shows; its title opens the whole list.
const externalRowLength = 30;

/// An Accueil row from a Moonbase list. Hidden while it loads, without Moonbase, or when the list fails.
class ExternalListRow extends ConsumerWidget {
  final DashboardSorting section;
  final EdgeInsets contentPadding;
  const ExternalListRow({required this.section, required this.contentPadding, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!watchSectionOffered(ref, section)) {
      return const SizedBox.shrink();
    }
    final entries = ref.watch(externalListProvider(section)).value ?? const [];
    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }
    final shown = entries.take(externalRowLength).toList();
    return HorizontalList<ExternalEntry>(
      contentPadding: contentPadding,
      label: section.label(context),
      dominantRatio: 2 / 3,
      onLabelClick: () => context.pushRoute(ExternalListRoute(section: section.name)),
      items: shown,
      itemBuilder: (context, index) => LayoutBuilder(
        builder: (context, constraints) => SizedBox(
          width: (constraints.maxHeight - 28) * 2 / 3,
          child: ExternalPosterCard(entry: shown[index]),
        ),
      ),
    );
  }
}

/// A list title: ✓ Disponible opens it, ⏳ En cours d'ajout opens Mes ajouts, absent is subdued with "Ajouter"
/// (JellyBot's Ajouter search on its title) when the user can add titles with JellyBot.
class ExternalPosterCard extends ConsumerWidget {
  final ExternalEntry entry;
  final bool autofocus;
  const ExternalPosterCard({required this.entry, this.autofocus = false, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    // Mes ajouts stays for users who can no longer add; adding itself needs the permission.
    final jellybot = configuredJellybotBaseUrl(ref.read(sharedPreferencesProvider)) != null;
    final canAdd = canAddTitles(ref.watch(jellybotCanAddProvider));
    final additions = jellybot
        ? ref.watch(jellybotAdditionsProvider()).value ?? const <AdditionDto>[]
        : const <AdditionDto>[];
    final state = externalAvailabilityOf(entry, additions);
    final item = entry.item;

    void add() => context.pushRoute(JellybotAddRoute(query: item.name));
    final VoidCallback? onTap = switch (state) {
      ExternalAvailability.available => () => context.router.push(DetailsRoute(id: entry.itemId!.replaceAll('-', ''))),
      ExternalAvailability.adding when jellybot => () {
        ref.read(jellybotActiveTabProvider.notifier).select(JellybotTab.myAdds);
        context.router.navigate(const JellybotRoute());
      },
      ExternalAvailability.missing when canAdd => add,
      _ => null,
    };

    // The app's focus outline on TV; its ExcludeFocus keeps "+ Ajouter" (touch) from being a second stop, OK on the
    // card already adds.
    return FocusButton(
      autoFocus: autofocus,
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Opacity(
                  opacity: state == ExternalAvailability.missing ? 0.45 : 1,
                  child: AddTitlePoster(
                    title: item.name,
                    // On Jellyfin: the item's own poster.
                    posterUrl: entry.itemId != null
                        ? ref.read(imageUtilityProvider).getItemsImageUrl(entry.itemId, maxHeight: 600, maxWidth: 400)
                        : item.posterUrl,
                    badge: switch (state) {
                      ExternalAvailability.available => _StateBadge(
                        icon: IconsaxPlusBold.tick_circle,
                        label: l10n.externalAvailable,
                      ),
                      ExternalAvailability.adding => _StateBadge(
                        icon: IconsaxPlusBold.timer_1,
                        label: l10n.externalAdding,
                      ),
                      ExternalAvailability.missing => null,
                    },
                  ),
                ),
                if (state == ExternalAvailability.missing && canAdd)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: FilledButton.tonalIcon(
                      onPressed: add,
                      icon: const Icon(IconsaxPlusLinear.add, size: 16),
                      label: Text(l10n.jellybotAddButton),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.year == null ? item.name : '${item.name} (${item.year})',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _StateBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  const _StateBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: scheme.onTertiaryContainer, fontWeight: FontWeight.w700);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Icon(icon, size: 12, color: scheme.onTertiaryContainer),
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
          ),
        ],
      ),
    );
  }
}
