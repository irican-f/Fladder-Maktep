import 'dart:developer';
import 'dart:math' as math;

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/fladder_image.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/modal_side_sheet.dart';
import 'package:fladder/widgets/shared/tv_focus_card.dart';
import 'package:fladder/util/books/book_labels.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

Future<void> showBookViewerChapters(
  BuildContext context,
  StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider, {
  Function(BookModel book)? onPressed,
  bool chaptersOnly = false,
}) async {
  if (AdaptiveLayout.of(context).isDesktop) {
    return showModalSideSheet(
      context,
      content: BookViewerChapters(provider: provider, onPressed: onPressed, chaptersOnly: chaptersOnly),
    );
  } else {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => BookViewerChapters(provider: provider, onPressed: onPressed, chaptersOnly: chaptersOnly),
    );
  }
}

class BookViewerChapters extends ConsumerStatefulWidget {
  final StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider;
  final Function(BookModel book)? onPressed;
  final bool chaptersOnly;
  const BookViewerChapters({required this.provider, this.onPressed, this.chaptersOnly = false, super.key});

  @override
  ConsumerState<BookViewerChapters> createState() => _BookViewerChaptersState();
}

class _BookViewerChaptersState extends ConsumerState<BookViewerChapters> {
  late final double _rowHeight = 24 + MediaQuery.textScalerOf(context).scale(48);
  late final ScrollController _scroll = ScrollController(initialScrollOffset: math.max(0, _current - 2) * _rowHeight);

  List<BookModel> _shown(List<BookModel> books) =>
      widget.chaptersOnly ? books.where((e) => e.unit.kind == BookUnitKind.chapter).toList() : books;

  /// The book being read, else the first one: where the list opens and a remote lands.
  late final int _current = math.max(
    0,
    _shown(ref.read(widget.provider).chapters).indexWhere((e) => e.id == ref.read(bookViewerProvider).book?.id),
  );

  @override
  void initState() {
    super.initState();
    // What was read since the reader opened.
    final book = ref.read(bookViewerProvider).book;
    if (book != null) {
      Future.microtask(() async {
        try {
          await ref.read(widget.provider.notifier).fetchDetails(book);
        } catch (e) {
          log('Unable to refresh the list of books: $e');
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.localized;
    final currentId = ref.watch(bookViewerProvider.select((value) => value.book?.id));
    final books = _shown(ref.watch(widget.provider.select((value) => value.chapters)));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(l10n.bookReaderBooks, style: theme.textTheme.titleLarge),
        ),
        const Divider(),
        Flexible(
          child: ListView.builder(
            controller: _scroll,
            shrinkWrap: books.length < 30,
            padding: EdgeInsets.fromLTRB(8, 0, 8, MediaQuery.paddingOf(context).bottom + 8),
            itemExtent: _rowHeight,
            itemCount: books.length,
            itemBuilder: (context, index) {
              final book = books[index];
              final isCurrent = book.id == currentId;
              final onCard = isCurrent ? theme.colorScheme.onSecondaryContainer : theme.colorScheme.onSurface;
              return TvFocusCard(
                key: ValueKey(book.id),
                autofocus: index == _current,
                margin: const EdgeInsets.symmetric(vertical: 2),
                color: isCurrent ? theme.colorScheme.secondaryContainer : theme.colorScheme.surfaceContainer,
                onTap: () => isCurrent ? Navigator.of(context).pop() : widget.onPressed?.call(book),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    spacing: 16,
                    children: [
                      AspectRatio(
                        aspectRatio: 0.7,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: FladderImage(image: book.getPosters?.primary),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              book.unitTitle(l10n),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(color: onCard),
                            ),
                            if (book.rangeLabel(l10n, short: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone)
                                case final range?)
                              Text(
                                range,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(color: onCard),
                              ),
                          ],
                        ),
                      ),
                      _ReadingState(book: book, isCurrent: isCurrent, color: onCard),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// "En cours", "Lu", "Page 12", or nothing for a book not started.
class _ReadingState extends StatelessWidget {
  const _ReadingState({required this.book, required this.isCurrent, required this.color});

  final BookModel book;
  final bool isCurrent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final (icon, text) = switch (book.userData) {
      _ when isCurrent => (Icons.menu_book_rounded, l10n.bookReaderCurrent),
      final data when data.played => (Icons.check_rounded, l10n.bookStateRead),
      final data when data.playbackPositionTicks > 0 => (null, book.positionLabel(l10n)),
      _ => (null, null),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        if (icon != null) Icon(icon, size: 18, color: color),
        if (text != null) Text(text, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color)),
      ],
    );
  }
}
