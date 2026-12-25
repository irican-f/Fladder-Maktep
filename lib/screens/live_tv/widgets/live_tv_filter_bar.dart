import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/screens/shared/outlined_text_field.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/position_provider.dart';
import 'package:fladder/widgets/shared/enum_selection.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

String liveTvLanguageLabel(AppLocalizations l10n, String code) {
  final name = l10n.liveTvLanguageName(code);
  return name == code ? code.toUpperCase() : name;
}

String liveTvCategoryLabel(AppLocalizations l10n, LiveTvChannelCategory category) => switch (category) {
  LiveTvChannelCategory.general => l10n.categoryGeneral,
  LiveTvChannelCategory.sports => l10n.categorySports,
  LiveTvChannelCategory.cinema => l10n.categoryCinema,
  LiveTvChannelCategory.kids => l10n.categoryKids,
  LiveTvChannelCategory.documentary => l10n.categoryDocumentary,
  LiveTvChannelCategory.music => l10n.categoryMusic,
  LiveTvChannelCategory.news => l10n.categoryNews,
  LiveTvChannelCategory.entertainment => l10n.categoryEntertainment,
  LiveTvChannelCategory.other || LiveTvChannelCategory.swaggerGeneratedUnknown => l10n.categoryOther,
};

/// The search, how many channels it leaves, and the two filters.
class LiveTvFilterBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode searchFocus;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  /// Null while there is nothing to count.
  final int? count;

  const LiveTvFilterBar({
    required this.controller,
    required this.searchFocus,
    required this.onSubmitted,
    required this.onClear,
    required this.count,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final countText = count == null
        ? null
        : Text(
            l10n.liveTvChannelCount(count!),
            style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        // Same look as the search field of a library.
        PositionRoundedClip(
          child: ColoredBox(
            color: theme.colorScheme.surfaceContainerLow,
            child: OutlinedTextField(
              controller: controller,
              focusNode: searchFocus,
              placeHolder: l10n.liveTvSearchHint,
              textInputAction: TextInputAction.search,
              onSubmitted: onSubmitted,
              decoration: InputDecoration(
                hintText: l10n.liveTvSearchHint,
                prefixIcon: const Icon(IconsaxPlusLinear.search_normal),
                suffixIcon: ListenableBuilder(
                  listenable: controller,
                  // With a remote, Back clears the search.
                  builder: (context, _) =>
                      controller.text.isEmpty || AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad
                      ? const SizedBox.shrink()
                      : IconButton(tooltip: l10n.clear, onPressed: onClear, icon: const Icon(Icons.close_rounded)),
                ),
                contentPadding: const EdgeInsets.only(top: 13),
                border: InputBorder.none,
              ),
            ),
          ),
        ),
        if (AdaptiveLayout.viewSizeOf(context) == ViewSize.phone)
          const LiveTvFilterButtons()
        else
          Row(
            spacing: 12,
            children: [
              Expanded(child: countText ?? const SizedBox.shrink()),
              const LiveTvFilterButtons(),
            ],
          ),
      ],
    );
  }
}

class LiveTvFilterButtons extends ConsumerWidget {
  const LiveTvFilterButtons({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final filters = ref.watch(liveTvFiltersProvider);
    final memories = ref.read(liveTvMemoriesProvider.notifier);

    ItemActionButton option(String label, int? count, {required bool selected, required VoidCallback onChosen}) =>
        ItemActionButton(label: Text(count == null ? label : '$label · $count'), selected: selected, action: onChosen);

    final (:language, :category, :languages, :categories) = filters;
    final theme = Theme.of(context);
    // Both on one line: the choice alone, or what there is to choose.
    final isPhone = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone;
    return Theme(
      // Quiet like the ones of a library: the accent is for the focus.
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primaryContainer: theme.colorScheme.secondaryContainer,
          onPrimaryContainer: theme.colorScheme.onSecondaryContainer,
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (languages.isNotEmpty)
            EnumBox(
              current: isPhone
                  ? (language == null ? l10n.bookLanguage : liveTvLanguageLabel(l10n, language))
                  : l10n.liveTvFilterLanguage(
                      language == null ? l10n.bookLanguageAll : liveTvLanguageLabel(l10n, language),
                    ),
              itemBuilder: (_) => [
                option(
                  l10n.bookLanguageAll,
                  null,
                  selected: language == null,
                  onChosen: () => memories.chooseLanguage(null),
                ),
                for (final (:value, :count) in languages)
                  option(
                    liveTvLanguageLabel(l10n, value),
                    count,
                    selected: value == language,
                    onChosen: () => memories.chooseLanguage(value),
                  ),
              ],
            ),
          if (categories.length > 1)
            EnumBox(
              current: isPhone
                  ? (category == null ? l10n.liveTvCategory : liveTvCategoryLabel(l10n, category))
                  : l10n.liveTvFilterCategory(
                      category == null ? l10n.bookLanguageAll : liveTvCategoryLabel(l10n, category),
                    ),
              itemBuilder: (_) => [
                option(
                  l10n.bookLanguageAll,
                  null,
                  selected: category == null,
                  onChosen: () => memories.chooseCategory(null),
                ),
                for (final (:value, :count) in categories)
                  option(
                    liveTvCategoryLabel(l10n, value),
                    count,
                    selected: value == category,
                    onChosen: () => memories.chooseCategory(value),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
