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
          ] else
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

/// In place of a page whose image is damaged.
class BookPageError extends StatelessWidget {
  const BookPageError({required this.page, super.key});

  final int page;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        const Icon(Icons.broken_image_rounded),
        Text(context.localized.bookReaderPageError('$page'), textAlign: TextAlign.center),
      ],
    ),
  );
}
