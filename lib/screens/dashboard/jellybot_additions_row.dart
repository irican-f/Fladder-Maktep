import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_addition.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/jellybot_tab_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/screens/jellybot/widgets/add_title_poster.dart';
import 'package:fladder/screens/jellybot/widgets/addition_status.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/horizontal_list.dart';

/// Accueil row "En cours d'ajout" (spec §6, mockup HomeRow): poster cards with a status overlay and bar, and a
/// "Mes ajouts ›" link that opens JellyBot on that tab.
class JellybotAdditionsRow extends ConsumerWidget {
  final List<AdditionDto> additions;
  final EdgeInsets contentPadding;

  const JellybotAdditionsRow({required this.additions, required this.contentPadding, super.key});

  void _openMyAdds(BuildContext context, WidgetRef ref) {
    ref.read(jellybotActiveTabProvider.notifier).select(JellybotTab.myAdds);
    HomeTabs.jellybot.navigate(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    return HorizontalList<AdditionDto>(
      contentPadding: contentPadding,
      label: l10n.homeJellybotAdditions,
      autoFocus: ref.read(argumentsStateProvider).htpcMode ? FocusProvider.autoFocusOf(context) : false,
      dominantRatio: 2 / 3,
      items: additions,
      titleActions: [
        TextButton.icon(
          onPressed: () => _openMyAdds(context, ref),
          iconAlignment: IconAlignment.end,
          icon: const Icon(IconsaxPlusLinear.arrow_right_3, size: 16),
          label: Text(l10n.jellybotTabMyAdds),
        ),
      ],
      itemBuilder: (context, index) {
        final addition = additions[index];
        return _AdditionCard(
          key: ValueKey(addition.id),
          addition: addition,
          onTap: canPlayAddition(addition)
              ? () => context.router.push(DetailsRoute(id: addition.jellyfinItemId!.replaceAll('-', '')))
              : () => _openMyAdds(context, ref),
        );
      },
    );
  }
}

class _AdditionCard extends StatelessWidget {
  final AdditionDto addition;
  final VoidCallback onTap;

  const _AdditionCard({required this.addition, required this.onTap, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = additionTitle(context, addition);
    final color = additionStatusColor(context, addition, onDark: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        FocusButton(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            children: [
              AddTitlePoster(title: title, posterUrl: addition.posterUrl),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black.withAlpha(0), Colors.black.withAlpha(200)],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 24, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 6,
                        children: [
                          Text(
                            additionStatusText(context, addition, short: true),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: additionShowsProgress(addition) ? Colors.white : color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (additionShowsProgress(addition))
                            LinearProgressIndicator(
                              value: additionProgressValue(addition),
                              minHeight: 3,
                              borderRadius: BorderRadius.circular(2),
                              backgroundColor: Colors.white24,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}
