import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/movie_model.dart';
import 'package:fladder/models/items/series_model.dart';
import 'package:fladder/models/reviews/review_model.dart';
import 'package:fladder/providers/reviews_provider.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/outlined_text_field.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/modal_bottom_sheet.dart';
import 'package:fladder/widgets/shared/selectable_icon_button.dart';

/// The details page's "☆ Noter" button, "★ 8" once rated. Movies and series only, and only with the
/// JellyMaktep plugin; nothing at all otherwise.
class ReviewButton extends ConsumerWidget {
  final ItemBaseModel item;
  const ReviewButton({required this.item, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if ((item is! MovieModel && item is! SeriesModel) || !watchReviewsAvailable(ref)) {
      return const SizedBox.shrink();
    }
    final score = watchMyScore(ref, item);
    return SelectableIconButton(
      refreshOnEnd: false,
      selected: score != null,
      icon: IconsaxPlusLinear.star_1,
      selectedIcon: IconsaxPlusBold.star_1,
      label: score == null ? context.localized.reviewRate : '$score',
      // Not awaited: the button would spin behind the sheet.
      onPressed: () {
        showReviewSheet(context, item);
      },
    );
  }
}

Future<void> showReviewSheet(BuildContext context, ItemBaseModel item) => showBottomSheetPill(
  context: context,
  content: (context, scrollController) => _ReviewSheet(item: item, scrollController: scrollController),
);

class _ReviewSheet extends ConsumerWidget {
  final ItemBaseModel item;
  final ScrollController scrollController;
  const _ReviewSheet({required this.item, required this.scrollController});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final review = ref.watch(myReviewProvider(item.id));
    return review.when(
      data: (review) => _ReviewForm(item: item, review: review, scrollController: scrollController),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: SelectableText.rich(
          TextSpan(
            text: '$error',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ),
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _ReviewForm extends ConsumerStatefulWidget {
  final ItemBaseModel item;
  final Review? review;
  final ScrollController scrollController;
  const _ReviewForm({required this.item, required this.review, required this.scrollController});

  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  late int? score = widget.review?.score;
  late final comment = TextEditingController(text: widget.review?.comment ?? '');
  bool busy = false;

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function(ReviewsClient client) action, String done) async {
    setState(() => busy = true);
    try {
      await action(ref.read(reviewsClientProvider));
      ref.invalidate(myScoresProvider);
      ref.invalidate(myReviewProvider(widget.item.id));
      if (mounted) {
        Navigator.of(context).pop();
      }
      FladderSnack.show(done);
    } catch (e, stackTrace) {
      FladderSnack.showException(e, stackTrace: stackTrace);
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final score = this.score;
    return ListView(
      controller: widget.scrollController,
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        Text(l10n.reviewYourScore, style: theme.textTheme.titleLarge),
        Text(
          '${widget.item.name} · ${l10n.reviewPrivate}',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        _ScoreRow(score: score, onChanged: busy ? null : (value) => setState(() => this.score = value)),
        const SizedBox(height: 12),
        // The app's field: on TV, OK opens its keyboard and Down moves on to Save (a raw TextField keeps the arrows).
        OutlinedTextField(
          controller: comment,
          enabled: !busy,
          maxLines: 5,
          placeHolder: l10n.reviewComment,
          inputFormatters: [LengthLimitingTextInputFormatter(reviewMaxComment)],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (widget.review != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                onPressed: busy ? null : () => run((client) => client.delete(widget.item.id), l10n.reviewDeleted),
                child: Text(l10n.delete),
              ),
            const Spacer(),
            FilledButton(
              onPressed: busy || score == null
                  ? null
                  : () => run((client) => client.save(widget.item.id, score, comment.text), l10n.reviewSaved),
              child: Text(l10n.save),
            ),
          ],
        ),
      ],
    );
  }
}

/// 1 to 10, coloured by band. One focus stop: on TV left/right pick the score, down goes on to the comment.
class _ScoreRow extends StatefulWidget {
  final int? score;
  final ValueChanged<int>? onChanged;
  const _ScoreRow({required this.score, required this.onChanged});

  @override
  State<_ScoreRow> createState() => _ScoreRowState();
}

class _ScoreRowState extends State<_ScoreRow> {
  bool focused = false;

  KeyEventResult onKey(FocusNode node, KeyEvent event) {
    final onChanged = widget.onChanged;
    if (onChanged == null || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => -1,
      LogicalKeyboardKey.arrowRight => 1,
      _ => 0,
    };
    if (step == 0) {
      return KeyEventResult.ignored;
    }
    final current = widget.score ?? (step > 0 ? reviewMinScore - 1 : reviewMaxScore + 1);
    onChanged((current + step).clamp(reviewMinScore, reviewMaxScore));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Focus(
      autofocus: true,
      onKeyEvent: onKey,
      onFocusChange: (value) => setState(() => focused = value),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: focused ? scheme.primary : Colors.transparent, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            spacing: 6,
            children: [
              for (var value = reviewMinScore; value <= reviewMaxScore; value++)
                Expanded(
                  child: _ScoreCell(
                    value: value,
                    selected: value == widget.score,
                    color: scoreBandColor(value),
                    onTap: widget.onChanged == null ? null : () => widget.onChanged!(value),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreCell extends StatelessWidget {
  final int value;
  final bool selected;
  final Color color;
  final VoidCallback? onTap;
  const _ScoreCell({required this.value, required this.selected, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w800, color: selected ? scheme.onPrimary : color),
          ),
        ),
      ),
    );
  }
}

/// A score's colour on the 1-10 row and wherever a score is shown: 1-4 red, 5-6 yellow, 7-10 green.
Color scoreBandColor(int value) => switch (scoreBandOf(value)) {
  ScoreBand.low => Colors.redAccent,
  ScoreBand.mid => Colors.amber,
  ScoreBand.high => Colors.greenAccent,
};
