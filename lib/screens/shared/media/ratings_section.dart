import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/mdb_rating.dart';
import 'package:fladder/models/reviews/review_model.dart';
import 'package:fladder/providers/moonbase_ratings_provider.dart';
import 'package:fladder/screens/shared/media/external_urls.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/sticky_header_text.dart';

/// The details page's "Ratings" section: one card per source with a score. Cards open the source's page,
/// except on TV where there is no browser to open, so they are left out of focus.
class RatingsSection extends StatelessWidget {
  final List<MdbRating> ratings;
  const RatingsSection({required this.ratings, super.key});

  @override
  Widget build(BuildContext context) {
    final tv = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;
    final cards = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: ratings.map((rating) => _RatingCard(rating: rating, openable: !tv)).toList(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        StickyHeaderText(label: context.localized.ratings),
        const SizedBox(height: 8),
        tv ? ExcludeFocus(child: cards) : cards,
      ],
    );
  }
}

class _RatingCard extends StatelessWidget {
  final MdbRating rating;
  final bool openable;
  const _RatingCard({required this.rating, required this.openable});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url = rating.url;
    final kind = switch (rating.source) {
      'tomatoes' => context.localized.ratingsCritics,
      'popcorn' => context.localized.ratingsAudience,
      'metacriticuser' => context.localized.ratingsUsers,
      _ => rating.label,
    };
    final votes = rating.votes;
    final caption = theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return SizedBox(
      width: 112,
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: theme.colorScheme.surfaceContainerHigh,
        child: InkWell(
          onTap: openable && url != null && url.isNotEmpty ? () => launchUrl(context, url) : null,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                RatingLogo(rating: rating, size: 22),
                Text(
                  rating.displayValue ?? "",
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(kind, style: caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (votes != null && votes > 0)
                  Text(
                    context.localized.ratingsVotes(NumberFormat.compact().format(votes)),
                    style: caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A source's logo, or its name when the source has no logo.
class RatingLogo extends StatelessWidget {
  final MdbRating rating;
  final double size;
  const RatingLogo({required this.rating, this.size = 16, super.key});

  @override
  Widget build(BuildContext context) {
    final asset = rating.logoAsset;
    if (asset == null) {
      return Text(rating.label, style: Theme.of(context).textTheme.labelMedium);
    }
    return SvgPicture.asset(
      asset,
      height: size,
      semanticsLabel: rating.label,
      errorBuilder: (context, error, stackTrace) => Text(rating.label),
    );
  }
}

/// Under a poster sorted by a rating, the main score takes the community star's place:
/// `[IMDb] 8.3 · 🍅 100 %` (community sort) or `🍅 100 % · [IMDb] 8.3` (critics' sort), on one line that
/// ellipsizes. Only these sorts fetch ratings for posters; without a main score the line is [child], today's.
class MainScorePrefix extends ConsumerWidget {
  final ItemBaseModel item;
  final bool criticsFirst;
  final Widget child;
  const MainScorePrefix({required this.item, required this.criticsFirst, required this.child, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final main = mainRating(watchItemRatings(ref, item));
    if (main == null) {
      return child;
    }
    final critics = item.overview.criticRating;
    // The tomato as today's line draws it: fresh or rotten svg, 4px, then '92 %'.
    final tomato = critics == null
        ? null
        : [
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: SvgPicture.asset(
                  critics >= 60 ? 'assets/ratings/tomato_fresh.svg' : 'assets/ratings/tomato_rotten.svg',
                  width: 14,
                  height: 14,
                ),
              ),
            ),
            TextSpan(text: '${critics.round()} %'),
          ];
    // The main score with the details chips' logo, as tall as the tomato, and no chip around it.
    final score = [
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsets.only(right: 4),
          child: RatingLogo(rating: main, size: 14),
        ),
      ),
      TextSpan(text: main.displayValue),
    ];
    final parts = (criticsFirst ? [tomato, score] : [score, tomato]).nonNulls.toList();
    return Text.rich(
      TextSpan(
        children: [
          for (final (index, part) in parts.indexed) ...[if (index > 0) const TextSpan(text: ' · '), ...part],
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Whether [subTitle] is a rating sort's line that shows a score, which then takes the year's place.
bool showsMainScore(WidgetRef ref, Widget? subTitle) => switch (subTitle) {
  MainScorePrefix(:final item) => mainRating(watchItemRatings(ref, item)) != null,
  MyScoreLine() => true,
  _ => false,
};

/// Under a poster in the "Ma note" sort: `★ 9 • [IMDb] 8.3`, my score then the main score with its logo, in the
/// year's place. Only built for a rated title; an unrated one has no line and keeps its year.
class MyScoreLine extends ConsumerWidget {
  final ItemBaseModel item;

  /// Someone else's score (a friend's profile); mine by default.
  final int? score;

  /// Ends the line with a comment icon: the score comes with a comment.
  final bool hasComment;
  const MyScoreLine({required this.item, this.score, this.hasComment = false, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = this.score ?? item.myScore ?? 0;
    final main = mainRating(watchItemRatings(ref, item));
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: myScoreLabel(score), style: const TextStyle(fontWeight: FontWeight.bold)),
          if (main != null) const TextSpan(text: ' • '),
          if (main != null) ...[
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: RatingLogo(rating: main, size: 14),
              ),
            ),
            TextSpan(text: main.displayValue),
          ],
          if (hasComment) ...[
            const TextSpan(text: ' • '),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Icon(
                IconsaxPlusLinear.message,
                size: DefaultTextStyle.of(context).style.fontSize ?? 14,
                color: DefaultTextStyle.of(context).style.color,
              ),
            ),
          ],
        ],
      ),
      semanticsLabel: myScoreLine(
        score,
        mainLabel: main?.label,
        mainValue: main?.displayValue,
        comment: hasComment ? context.localized.reviewComment : null,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

extension on ItemBaseModel {
  /// My score from the item's own user data (the plugin mirrors it there), so posters need no cache.
  int? get myScore => userData.rating?.round();
}
