import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/books/book_labels.dart';

/// Shown before the first page and after the last one, with the book to go to.
class BookViewerEdgePage extends StatelessWidget {
  const BookViewerEdgePage({
    required this.atEnd,
    required this.book,
    required this.neighbour,
    required this.onOpen,
    this.alignment = CrossAxisAlignment.center,
    this.onChoose,
    this.missing,
    this.focusNode,
    super.key,
  });

  final bool atEnd;
  final BookModel? book;

  /// Next book at the end, previous one at the start.
  final BookModel? neighbour;
  final void Function(BookModel book) onOpen;
  final CrossAxisAlignment alignment;

  /// Set when books follow but which one is unknown: the user picks it.
  final VoidCallback? onChoose;

  /// Offline: the book that really follows, when it is not on this device.
  final BookModel? missing;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final title = book == null ? '' : book!.unitTitle(l10n);
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: alignment,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              atEnd ? l10n.bookReaderEnd(title) : l10n.bookReaderStart(title),
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 32),
          if (missing case final missing?) ...[
            Text(
              l10n.bookNotOnDevice(missing.unitTitle(l10n)),
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
          ],
          if (neighbour case final neighbour?) ...[
            Text(atEnd ? l10n.bookReaderNext : l10n.bookReaderPrevious, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            FilledButton(
              focusNode: focusNode,
              style: ButtonStyle(side: focusedBorder(theme.colorScheme.onSurface)),
              onPressed: () => onOpen(neighbour),
              child: Text(neighbour.unitTitle(l10n)),
            ),
          ] else if (onChoose case final onChoose?) ...[
            Text(l10n.bookReaderChooseNext, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            FilledButton(
              focusNode: focusNode,
              style: ButtonStyle(side: focusedBorder(theme.colorScheme.onSurface)),
              onPressed: onChoose,
              child: Text(l10n.bookChooseChapter),
            ),
          ] else if (missing == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 16,
                  children: [
                    const Icon(Icons.info_rounded),
                    Flexible(child: Text(atEnd ? l10n.bookReaderNoNext : l10n.bookReaderNoPrevious)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Material's own focus tint can't be seen from a couch.
WidgetStateProperty<BorderSide?> focusedBorder(Color color) => WidgetStateProperty.resolveWith(
  (states) => states.contains(WidgetState.focused) ? BorderSide(color: color, width: 3) : null,
);

/// In place of a page that can't be read.
class BookPageError extends StatelessWidget {
  const BookPageError({required this.page, super.key});

  final int page;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surfaceContainer,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Icon(Icons.broken_image_rounded, size: 40, color: colors.onSurfaceVariant),
            Text(
              context.localized.bookReaderPageError('$page'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Over the bottom of a page of which only a part is left.
class BookPageIncomplete extends StatelessWidget {
  const BookPageIncomplete({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(12)),
        child: Text(
          context.localized.bookReaderPageIncomplete,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white),
        ),
      ),
    ),
  );
}
