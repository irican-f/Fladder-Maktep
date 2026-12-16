import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/reviews/review_model.dart';
import 'package:fladder/providers/reviews_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/screens/shared/nested_sliver_appbar.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/fladder_image.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/sliver_list_padding.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';

/// "Mes critiques": my reviews, newest first or best first. A row opens the title's details page, where the review
/// is edited.
@RoutePage()
class MyReviewsPage extends ConsumerStatefulWidget {
  const MyReviewsPage({super.key});

  @override
  ConsumerState<MyReviewsPage> createState() => _MyReviewsPageState();
}

class _MyReviewsPageState extends ConsumerState<MyReviewsPage> {
  ReviewOrder order = ReviewOrder.recent;

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final padding = AdaptiveLayout.adaptivePadding(context);
    final reviews = ref.watch(myReviewListProvider(order));
    return PullToRefresh(
      refreshOnStart: false,
      contextRefresh: false,
      onRefresh: () async => ref.invalidate(myScoresProvider),
      child: (context) => NestedScaffold(
        body: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          controller: AdaptiveLayout.scrollOf(context, HomeTabs.myReviews),
          slivers: [
            if (AdaptiveLayout.viewSizeOf(context) == ViewSize.phone)
              NestedSliverAppBar(parent: context, route: LibrarySearchRoute())
            else
              const DefaultSliverTopBadding(),
            SliverPadding(
              padding: padding,
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Text(l10n.myReviews, style: Theme.of(context).textTheme.headlineSmall),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (value, label) in [
                          (ReviewOrder.recent, l10n.reviewOrderRecent),
                          (ReviewOrder.score, l10n.reviewOrderBest),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: order == value,
                            onSelected: (_) => setState(() => order = value),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            ...reviews.when(
              data: (rows) => [
                if (rows.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: Text(l10n.reviewsEmpty, style: Theme.of(context).textTheme.titleMedium)),
                  )
                else
                  SliverPadding(
                    padding: padding,
                    sliver: SliverList.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) => FocusProvider(
                        autoFocus: index == 0,
                        child: _ReviewRow(review: rows[index].review, item: rows[index].item),
                      ),
                    ),
                  ),
              ],
              error: (error, _) => [
                SliverPadding(
                  padding: padding,
                  sliver: SliverToBoxAdapter(
                    child: SelectableText.rich(
                      TextSpan(
                        text: '$error',
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ),
                  ),
                ),
              ],
              loading: () => [
                const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator())),
              ],
            ),
            const DefaultSliverBottomPadding(),
          ],
        ),
      ),
    );
  }
}

/// Poster, title, `Film · 2019 · 3 déc.`, `★ 8`, the comment's first line or "Pas de commentaire".
class _ReviewRow extends ConsumerWidget {
  final Review review;
  final ItemBaseModel item;
  const _ReviewRow({required this.review, required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final reviewedAt = review.reviewedAt;
    final meta = [
      item.type.label(l10n),
      item.overview.yearAired?.toString(),
      if (reviewedAt != null)
        DateFormat.MMMd(Localizations.localeOf(context).toLanguageTag()).format(reviewedAt.toLocal()),
    ].nonNulls.join(' · ');
    final firstLine = review.firstLine;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: theme.colorScheme.surfaceContainerLow,
        child: InkWell(
          // TV: the first row takes focus, with a tint strong enough to see from the couch.
          autofocus: FocusProvider.autoFocusOf(context) && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad,
          focusColor: theme.colorScheme.primary.withValues(alpha: 0.35),
          onTap: () => item.navigateTo(context, ref: ref),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 52,
                    height: 78,
                    child: FladderImage(
                      image: item.images?.primary,
                      imageErrorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(item.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      Text(meta, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                          child: Text(
                            myScoreLabel(review.score),
                            style: TextStyle(fontWeight: FontWeight.w800, color: theme.colorScheme.onPrimaryContainer),
                          ),
                        ),
                      ),
                      Text(
                        firstLine == null ? l10n.reviewNoComment : '« $firstLine »',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
