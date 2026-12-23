import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/books/book_labels.dart';
import 'package:fladder/util/books/reading_progress.dart';
import 'package:fladder/util/fladder_image.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/item_base_model/item_base_model_extensions.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/ensure_visible.dart';
import 'package:fladder/widgets/shared/item_actions.dart';
import 'package:fladder/widgets/shared/modal_bottom_sheet.dart';

/// The books of a series: those without a number, the tomes, then the chapters.
class BookSeriesList extends StatefulWidget {
  final ReadingProgress progress;
  final void Function(BuildContext context, BookModel book) onOpen;

  /// On the Chapitres title, so that "Choisir le chapitre" can go there.
  final GlobalKey chaptersKey;

  /// On the first unread chapter, for the remote.
  final FocusNode chapterFocusNode;

  const BookSeriesList({
    required this.progress,
    required this.onOpen,
    required this.chaptersKey,
    required this.chapterFocusNode,
    super.key,
  });

  @override
  State<BookSeriesList> createState() => _BookSeriesListState();
}

class _BookSeriesListState extends State<BookSeriesList> {
  bool showFolded = false;

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    final current = progress.resume.book;
    final firstUnreadChapter = progress.chapters.where((e) => !progress.isRead(e)).firstOrNull;

    BookRow row(BookModel book) => BookRow(
      key: ValueKey(book.id),
      book: book,
      read: progress.isRead(book),
      current: book == current,
      focusNode: book == firstUnreadChapter ? widget.chapterFocusNode : null,
      onOpen: (context) => widget.onOpen(context, book),
    );

    return FocusTraversalGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (progress.unnumbered.isNotEmpty) ...[
            _SectionTitle(context.localized.mediaTypeBook(progress.unnumbered.length)),
            ...progress.unnumbered.map(row),
          ],
          if (progress.tomes.isNotEmpty) ...[_SectionTitle(context.localized.bookTomes), ...progress.tomes.map(row)],
          if (progress.chapters.isNotEmpty || progress.foldedChapters.isNotEmpty) ...[
            _SectionTitle(context.localized.bookChapters, key: widget.chaptersKey),
            ...progress.chapters.map(row),
            if (progress.foldedChapters.isNotEmpty)
              _FoldedChaptersRow(
                count: progress.foldedChapters.length,
                expanded: showFolded,
                onTap: () => setState(() => showFolded = !showFolded),
              ),
            if (showFolded) ...progress.foldedChapters.map(row),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
  );
}

class _FoldedChaptersRow extends StatelessWidget {
  final int count;
  final bool expanded;
  final VoidCallback onTap;
  const _FoldedChaptersRow({required this.count, required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) => FocusButton(
    onTap: onTap,
    onFocusChanged: (focused) {
      if (focused) {
        context.ensureVisible();
      }
    },
    child: Semantics(
      button: true,
      expanded: expanded,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          spacing: 12,
          children: [
            Icon(expanded ? Icons.expand_more_rounded : Icons.chevron_right_rounded),
            Expanded(child: Text(context.localized.bookFoldedChapters(count))),
          ],
        ),
      ),
    ),
  );
}

/// One tome or chapter. Opens the reader; the menu is behind the dots, a right click or a long press (OK on a remote).
class BookRow extends ConsumerWidget {
  final BookModel book;
  final bool read;

  /// The one "Reprendre" opens.
  final bool current;
  final FocusNode? focusNode;
  final void Function(BuildContext context) onOpen;

  const BookRow({
    required this.book,
    required this.read,
    required this.onOpen,
    this.current = false,
    this.focusNode,
    super.key,
  });

  List<ItemAction> _actions(BuildContext context, WidgetRef ref) =>
      book.generateActions(context, ref, exclude: {ItemActions.openParent, ItemActions.details});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final unsupported = book.unsupportedLabel(context.localized);
    final range = book.rangeLabel(context.localized);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: current
            ? theme.colorScheme.surfaceContainerHighest
            : theme.colorScheme.surfaceContainerLow.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Expanded(
              child: FocusButton(
                focusNode: focusNode,
                onTap: () => onOpen(context),
                onLongPress: () => showBottomSheetPill(
                  context: context,
                  item: book,
                  content: (sheetContext, scrollController) => ListView(
                    shrinkWrap: true,
                    controller: scrollController,
                    children: _actions(context, ref).listTileItems(sheetContext, useIcons: true),
                  ),
                ),
                onSecondaryTapDown: (details) =>
                    showItemContextMenu(context, ref, details.globalPosition, _actions(context, ref)),
                onFocusChanged: (focused) {
                  if (focused) {
                    context.ensureVisible();
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    spacing: 12,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(width: 44, height: 64, child: FladderImage(image: book.getPosters?.primary)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(
                              book.unitTitle(context.localized),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(color: read ? muted : null),
                            ),
                            if (range != null) Text(range, style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
                            if (unsupported != null)
                              Text(
                                unsupported,
                                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
                              ),
                          ],
                        ),
                      ),
                      if (book.userData.isFavourite)
                        Icon(
                          IconsaxPlusBold.heart,
                          size: 18,
                          color: Colors.red,
                          semanticLabel: context.localized.favorite,
                        ),
                      if (ReadingProgress.isUnfinished(book))
                        Text(
                          book.positionLabel(context.localized),
                          style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary),
                        )
                      else if (read)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 4,
                          children: [
                            Icon(Icons.check_rounded, size: 18, color: muted),
                            Text(
                              context.localized.bookStateRead,
                              style: theme.textTheme.labelLarge?.copyWith(color: muted),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad)
              PopupMenuButton(
                tooltip: context.localized.options,
                icon: const Icon(Icons.more_vert),
                itemBuilder: (_) => _actions(context, ref).popupMenuItems(useIcons: true),
              ),
          ],
        ),
      ),
    );
  }
}
