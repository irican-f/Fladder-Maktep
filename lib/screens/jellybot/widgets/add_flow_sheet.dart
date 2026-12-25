import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';
import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';
import 'package:fladder/providers/jellybot_add_flow_provider.dart';
import 'package:fladder/providers/jellybot_search_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/jellybot/widgets/add_title_poster.dart';
import 'package:fladder/screens/jellybot/widgets/book_add_parts.dart';
import 'package:fladder/screens/jellybot/widgets/book_language_badge.dart';
import 'package:fladder/screens/jellybot/widgets/jellybot_meta_chip.dart';
import 'package:fladder/screens/jellybot/widgets/language_badge.dart';
import 'package:fladder/screens/jellybot/widgets/quality_badge.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/html_entities.dart';

/// How the user left the add flow, for the caller to follow up.
enum AddFlowExit { viewMyAdds }

/// Opens the unified add flow for an admin's release pick [item]: starts the controller immediately (so extraction
/// begins before the sheet has even rendered) and presents an adaptive container — dialog on wide layouts, bottom
/// sheet on phones. Always resets the controller when the sheet closes.
Future<AddFlowExit?> showAddFlowSheet(
  BuildContext context,
  WidgetRef ref,
  ProviderSearchItemDto item, {
  MediaCategory? category,
  String? posterUrl,
}) {
  final addFlow = ref.read(jellybotAddFlowProvider.notifier);
  unawaited(
    addFlow.start(
      item,
      category ?? ref.read(jellybotSearchControllerProvider.notifier).searchState.category,
      posterUrl: posterUrl,
    ),
  );
  return _present(context, addFlow, width: 480);
}

/// Opens the summary confirm for a title of the Ajouter grid. [onAdded] is called when the sheet closes on a success.
Future<AddFlowExit?> showAddTitleFlow(BuildContext context, WidgetRef ref, AddTitleDto group, {VoidCallback? onAdded}) {
  final addFlow = ref.read(jellybotAddFlowProvider.notifier);
  addFlow.startGroup(group);
  return _present(context, addFlow, width: 680, onAdded: onAdded);
}

// Capture the notifier up front: the page's ref may be disposed by the time the sheet closes (auth redirect, deep
// navigation), but the keepAlive notifier itself stays valid.
Future<AddFlowExit?> _present(
  BuildContext context,
  JellybotAddFlow addFlow, {
  required double width,
  VoidCallback? onAdded,
}) async {
  final AddFlowExit? exit;
  if (AdaptiveLayout.layoutModeOf(context) == LayoutMode.single) {
    exit = await showModalBottomSheet<AddFlowExit>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // Root navigator: the jellybot pages live in the nested home-shell
      // navigator, whose overlay paints below the phone bottom navigation bar.
      useRootNavigator: true,
      builder: (_) => const AddFlowSheet(),
    );
  } else {
    exit = await showDialog<AddFlowExit>(
      context: context,
      builder: (_) => Dialog(
        child: SizedBox(width: width, child: const AddFlowSheet()),
      ),
    );
  }
  if (addFlow.succeeded) {
    onAdded?.call();
  }
  addFlow.cancel();
  return exit;
}

class AddFlowSheet extends ConsumerWidget {
  const AddFlowSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(jellybotAddFlowProvider);

    if (state == null) {
      return const SizedBox.shrink();
    }

    final isGroup = state.group != null;
    final isBook = isGroup && isBookTitle(state.group!);
    final showHeader = switch (state.step) {
      AddFlowStep.success => false,
      AddFlowStep.confirming || AddFlowStep.failure => !isGroup,
      _ => true,
    };

    return SafeArea(
      child: Padding(
        // Keeps the confirm step's text field above the keyboard on phones.
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isGroup ? 24 : 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showHeader) ...[_FlowHeader(state: state), const Divider(height: 24)],
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: switch (state.step) {
                  AddFlowStep.extracting => _ProgressStep(
                    key: const ValueKey('extracting'),
                    label: context.localized.jellybotAddFlowExtracting,
                  ),
                  AddFlowStep.committing => _ProgressStep(
                    key: const ValueKey('committing'),
                    label: isBook
                        ? context.localized.bookAddAdding
                        : isGroup
                        ? context.localized.jellybotAddAdding
                        : context.localized.jellybotAddFlowCommitting,
                  ),
                  AddFlowStep.seasonSelection => _SeasonStep(state: state),
                  AddFlowStep.duplicateCheck => _DuplicateStep(state: state),
                  AddFlowStep.confirming when isGroup => _GroupConfirmStep(state: state),
                  AddFlowStep.confirming => _ConfirmStep(state: state),
                  AddFlowStep.success => _SuccessStep(
                    title: state.mediaTitle ?? state.item.title ?? '',
                    bookResult: state.bookResult,
                    language: state.group == null ? null : bookLanguageOf(state.group!),
                  ),
                  AddFlowStep.failure => _FailureStep(state: state),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlowHeader extends StatelessWidget {
  final JellybotAddFlowState state;
  const _FlowHeader({required this.state});

  @override
  Widget build(BuildContext context) {
    final item = state.item;
    final thumb = state.previewLink?.thumbnailUrl ?? item.thumbnailUrl;
    final scheme = Theme.of(context).colorScheme;
    final language = state.group == null ? null : bookLanguageOf(state.group!);
    final isBook = state.category == MediaCategory.book || (state.group != null && isBookTitle(state.group!));
    final placeholder = Container(
      width: 48,
      height: 72,
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(6)),
      child: Icon(
        isBook ? IconsaxPlusLinear.book_1 : IconsaxPlusLinear.video_play,
        size: 20,
        color: scheme.onSurfaceVariant,
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: (thumb ?? '').isNotEmpty
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    thumb!,
                    width: 48,
                    height: 72,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
                )
              : placeholder,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titleBesideLanguage(
                  state.mediaTitle ?? decodeHtmlEntities(item.title ?? context.localized.unknown),
                  language,
                ),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if ((item.quality ?? state.previewLink?.quality ?? '').isNotEmpty)
                    QualityBadge(quality: (item.quality ?? state.previewLink?.quality)!),
                  if (language != null) BookLanguageBadge(language),
                  if ((item.language ?? '').isNotEmpty) LanguageBadge(language: item.language!),
                  if (item.year != null || state.previewLink?.productionYear != null)
                    JellybotMetaChip(
                      icon: IconsaxPlusLinear.calendar_1,
                      label: '${item.year ?? state.previewLink?.productionYear}',
                    ),
                  if (state.selectedSeason != null || item.season != null)
                    JellybotMetaChip(
                      icon: IconsaxPlusLinear.video_play,
                      label: '${context.localized.season(1)} ${state.selectedSeason ?? item.season}',
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          tooltip: context.localized.close,
          icon: const Icon(Icons.close, size: 20),
        ),
      ],
    );
  }
}

class _ProgressStep extends StatelessWidget {
  final String label;
  const _ProgressStep({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 12),
          Flexible(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _SeasonStep extends ConsumerWidget {
  final JellybotAddFlowState state;
  const _SeasonStep({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasons = state.availableSeasons ?? 0;
    final group = state.group;
    final firstNotOwned = List.generate(
      seasons,
      (i) => i + 1,
    ).where((season) => group == null || !seasonOnServer(group, season)).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.localized.jellybotSelectSeason, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: seasons,
            itemBuilder: (context, index) {
              final season = index + 1;
              final owned = group != null && seasonOnServer(group, season);
              return ListTile(
                autofocus: season == firstNotOwned,
                enabled: !owned,
                leading: const Icon(IconsaxPlusLinear.video_play),
                title: Text(
                  owned
                      ? context.localized.jellybotAddSeasonAvailable(season)
                      : context.localized.jellybotAddSeason(season),
                ),
                onTap: () => ref.read(jellybotAddFlowProvider.notifier).selectSeason(season),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DuplicateStep extends ConsumerWidget {
  final JellybotAddFlowState state;
  const _DuplicateStep({required this.state});

  void _openExisting(BuildContext context) {
    final id = state.existingMedia?.id;
    if (id == null || id.isEmpty) {
      return;
    }
    final router = context.router;
    Navigator.of(context).maybePop();
    router.push(DetailsRoute(id: id.replaceAll('-', '')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = state.existingMedia;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(IconsaxPlusLinear.warning_2, size: 18, color: theme.colorScheme.tertiary),
            const SizedBox(width: 8),
            Expanded(child: Text(context.localized.jellybotMediaExistsTitle, style: theme.textTheme.titleSmall)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          context.localized.jellybotMediaExistsMessage,
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ComparisonRow(
                    icon: IconsaxPlusBold.tick_circle,
                    iconColor: theme.colorScheme.tertiary,
                    label: context.localized.jellybotExistingTitle,
                    title: media?.title ?? context.localized.unknown,
                    year: media?.productionYear,
                  ),
                  const Divider(height: 16),
                  _ComparisonRow(
                    icon: IconsaxPlusLinear.link_21,
                    iconColor: theme.colorScheme.primary,
                    label: context.localized.jellybotAddedLinkTitle,
                    title: state.mediaTitle ?? decodeHtmlEntities(state.item.title ?? ''),
                    year: state.item.year ?? state.previewLink?.productionYear,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _ChoiceTile(
          icon: IconsaxPlusLinear.add_circle,
          title: context.localized.jellybotNoDifferentMedia,
          subtitle: context.localized.jellybotDifferentMediaSubtitle,
          primary: true,
          onTap: () => ref.read(jellybotAddFlowProvider.notifier).continueAfterDuplicate(),
        ),
        const SizedBox(height: 8),
        _ChoiceTile(
          icon: IconsaxPlusLinear.export_3,
          title: context.localized.jellybotYesSameMedia,
          subtitle: context.localized.jellybotSameMediaSubtitle,
          primary: false,
          onTap: () => _openExisting(context),
        ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool primary;
  final VoidCallback onTap;

  const _ChoiceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = primary ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Material(
      color: primary ? scheme.primaryContainer : scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: foreground),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: primary ? scheme.onPrimaryContainer : scheme.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: foreground)),
                  ],
                ),
              ),
              Icon(IconsaxPlusLinear.arrow_right_3, size: 16, color: foreground),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String title;
  final int? year;

  const _ComparisonRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.title,
    this.year,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: iconColor),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
              Text(
                year != null ? '$title ($year)' : title,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConfirmStep extends ConsumerStatefulWidget {
  final JellybotAddFlowState state;
  const _ConfirmStep({required this.state});

  @override
  ConsumerState<_ConfirmStep> createState() => _ConfirmStepState();
}

class _ConfirmStepState extends ConsumerState<_ConfirmStep> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.state.mediaTitle ?? decodeHtmlEntities(widget.state.item.title ?? ''),
  );

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _confirm() {
    ref.read(jellybotAddFlowProvider.notifier).confirm(_nameController.text);
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.state.previewLink;
    final theme = Theme.of(context);
    final aired = link?.airedEpisodesCount ?? 0;
    final total = link?.totalEpisodesCount ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.localized.jellybotConfirmAdd, style: theme.textTheme.titleSmall),
        if (aired > 0 || total > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '$aired / $total ${context.localized.jellybotEpisodes(total)}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        if ((widget.state.joinsSeries ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              spacing: 8,
              children: [
                Icon(IconsaxPlusLinear.info_circle, size: 18, color: theme.colorScheme.tertiary),
                Expanded(child: Text(context.localized.bookJoinsSeries(widget.state.joinsSeries!))),
              ],
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _nameController,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _confirm(),
          decoration: InputDecoration(labelText: context.localized.name, border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _confirm,
            icon: const Icon(IconsaxPlusLinear.tick_circle, size: 18),
            label: Text(context.localized.confirm),
          ),
        ),
      ],
    );
  }
}

class _GroupConfirmStep extends ConsumerWidget {
  final JellybotAddFlowState state;
  const _GroupConfirmStep({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = state.group!;
    final language = bookLanguageOf(group);
    final title = titleBesideLanguage(state.mediaTitle ?? group.title, language);
    final theme = Theme.of(context);
    final l10n = context.localized;
    final notifier = ref.read(jellybotAddFlowProvider.notifier);
    final seasons = addSeasonsOf(group);
    final canAdd = !isSeriesLike(group) || seasons.isEmpty || state.selectedSeason != null;
    final narrow = MediaQuery.sizeOf(context).width < 560;

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Text(
          l10n.jellybotAddConfirmTitle(title),
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        if (language != null) BookLanguageBadge(language),
        Text(
          addTitleMeta(context, group),
          style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (bookOf(group) case final book?)
          BookConfirmBody(title: group, book: book)
        else
          Text(l10n.jellybotAddConfirmBody, style: theme.textTheme.bodyLarge),
        if (isSeriesLike(group) && seasons.isNotEmpty) ...[
          Text(l10n.jellybotAddChooseSeason, style: theme.textTheme.titleSmall),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: seasons.map((season) {
              final owned = seasonOnServer(group, season);
              return ChoiceChip(
                label: Text(owned ? l10n.jellybotAddSeasonAvailable(season) : l10n.jellybotAddSeason(season)),
                selected: state.selectedSeason == season,
                onSelected: owned ? null : (_) => notifier.pickSeason(season),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              autofocus: true,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              onPressed: canAdd ? () => notifier.confirmGroup(state) : null,
              icon: const Icon(IconsaxPlusLinear.add),
              label: Text(l10n.jellybotAddButton),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      ],
    );

    final poster = SizedBox(
      width: narrow ? 110 : 190,
      child: AddTitlePoster(title: title, posterUrl: state.posterUrl ?? group.posterUrl),
    );

    return Row(
      key: const ValueKey('group-confirm'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: narrow ? 16 : 26,
      children: [
        poster,
        Expanded(child: details),
      ],
    );
  }
}

class _SuccessStep extends ConsumerWidget {
  final String title;
  final AddBookResultDto? bookResult;
  final BookLanguage? language;
  const _SuccessStep({required this.title, this.bookResult, this.language});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.localized;
    // Some sites failed and the others were already followed.
    final nothingNew = bookResult != null && (bookResult!.added ?? 0) == 0;
    return Semantics(
      liveRegion: true,
      child: Padding(
        key: const ValueKey('success'),
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: scheme.tertiaryContainer, shape: BoxShape.circle),
              child: Icon(Icons.check_rounded, size: 34, color: scheme.onTertiaryContainer),
            ),
            Text(
              nothingNew ? l10n.bookFollowed : l10n.jellybotAddSuccessTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (language case final language?) BookLanguageBadge(language),
            Text(
              nothingNew ? l10n.bookAlreadyFollowed : l10n.jellybotAddSuccessBody(titleBesideLanguage(title, language)),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            if (bookResult case final result?) BookFailedSites(result: result),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton(
                  autofocus: true,
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                  onPressed: () => Navigator.of(context).pop(AddFlowExit.viewMyAdds),
                  child: Text(l10n.jellybotAddViewMyAdds),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.jellybotAddSomethingElse),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String addFlowFailureText(AppLocalizations l10n, AddFlowFailure failure, {bool book = false}) => switch (failure) {
  AddFlowFailure.alreadyAdded => book ? l10n.bookAlreadyFollowed : l10n.jellybotAddAlreadyAdded,
  AddFlowFailure.previewExpired => l10n.jellybotAddFailed(l10n.jellybotAddReasonExpired),
  AddFlowFailure.extractionFailed => l10n.jellybotAddFailed(l10n.jellybotAddReasonNoVersion),
  AddFlowFailure.network => l10n.jellybotAddFailed(l10n.jellybotAddReasonUnreachable),
  AddFlowFailure.timedOut => l10n.bookAddTimedOut,
};

class _FailureStep extends ConsumerWidget {
  final JellybotAddFlowState state;
  const _FailureStep({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = context.localized;
    final failure = state.failure ?? AddFlowFailure.network;
    final isAdmin = ref.watch(userProvider.select((user) => user?.policy?.isAdministrator ?? false));
    final alreadyAdded = failure == AddFlowFailure.alreadyAdded;
    final message = addFlowFailureText(l10n, failure, book: state.group != null && isBookTitle(state.group!));
    return Column(
      key: const ValueKey('failure'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Icon(
              alreadyAdded ? IconsaxPlusBold.tick_circle : IconsaxPlusLinear.info_circle,
              color: alreadyAdded ? theme.colorScheme.tertiary : theme.colorScheme.error,
            ),
            Expanded(child: Text(message, style: theme.textTheme.bodyLarge)),
          ],
        ),
        // The server's own words are for admins: they can name providers and releases.
        if (isAdmin && (state.failureDetail ?? '').isNotEmpty)
          SelectableText(
            state.failureDetail!,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 12,
          runSpacing: 12,
          children: [
            if (!alreadyAdded)
              FilledButton.icon(
                autofocus: true,
                onPressed: () => ref.read(jellybotAddFlowProvider.notifier).retry(),
                icon: const Icon(IconsaxPlusLinear.refresh),
                label: Text(l10n.retry),
              ),
            OutlinedButton(
              autofocus: alreadyAdded,
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(l10n.close),
            ),
          ],
        ),
      ],
    );
  }
}
