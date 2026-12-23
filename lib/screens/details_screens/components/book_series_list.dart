import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/screens/details_screens/components/book_cover_placeholder.dart';
import 'package:fladder/screens/syncing/book_downloads.dart';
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
///
/// A box as tall as all its rows, which only builds those near the screen: the page scrolls as a whole and a series can
/// hold a thousand chapters. Rows have a fixed height, so any of them can be reached without building the others.
class BookSeriesList extends StatefulWidget {
  final ReadingProgress progress;
  final void Function(BuildContext context, BookModel book) onOpen;

  /// What is on this device or on its way.
  final Map<String, SyncedItem> downloads;

  /// False offline for a book that is not on this device.
  final bool Function(BookModel book)? canOpen;

  const BookSeriesList({
    required this.progress,
    required this.onOpen,
    this.downloads = const {},
    this.canOpen,
    super.key,
  });

  @override
  State<BookSeriesList> createState() => BookSeriesListState();
}

/// A section title, a book, or the row that unfolds the chapters (neither).
typedef _Line = ({String? title, BookModel? book});

class BookSeriesListState extends State<BookSeriesList> {
  /// Rows built before the first measure.
  static const _firstRows = 12;

  bool _showFolded = false;
  ScrollPosition? _position;

  /// The row [show] goes to; it holds [_targetFocus].
  BookModel? _target;
  final _targetFocus = FocusNode();

  List<_Line> _lines = const [];

  /// The top of each line, then the height of the list.
  List<double> _tops = const [0];
  int _first = 0;
  int _last = _firstRows;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_updateWindow);
      _position = position?..addListener(_updateWindow);
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_updateWindow);
    _targetFocus.dispose();
    super.dispose();
  }

  void _measure() {
    final l10n = context.localized;
    final progress = widget.progress;
    _Line title(String text) => (title: text, book: null);
    _Line row(BookModel book) => (title: null, book: book);
    _lines = [
      if (progress.unnumbered.isNotEmpty) ...[
        title(l10n.mediaTypeBook(progress.unnumbered.length)),
        ...progress.unnumbered.map(row),
      ],
      if (progress.tomes.isNotEmpty) ...[
        title(l10n.bookTomes),
        for (final tome in progress.tomes) ...[row(tome), ...progress.repairedOf(tome).map(row)],
      ],
      if (progress.chapters.isNotEmpty || progress.foldedChapters.isNotEmpty) ...[
        title(l10n.bookChapters),
        ...progress.chapters.map(row),
        if (progress.foldedChapters.isNotEmpty) (title: null, book: null),
        if (_showFolded) ...progress.foldedChapters.map(row),
      ],
    ];
    final titleHeight = _SectionTitle.heightOf(context);
    final rowHeight = BookRow.heightOf(context);
    _tops = [0];
    for (final line in _lines) {
      _tops.add(_tops.last + (line.title != null ? titleHeight : rowHeight));
    }
  }

  /// Where the list starts, in the page's scroll offsets.
  double? get _listTop {
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize
        ? RenderAbstractViewport.maybeOf(box)?.getOffsetToReveal(box, 0).offset
        : null;
  }

  int _lineAt(double offset) => (lowerBound(_tops, offset) - 1).clamp(0, _lines.length - 1);

  void _updateWindow() {
    final position = _position;
    if (!mounted || position == null || !position.hasViewportDimension || _lines.isEmpty) {
      return;
    }
    final top = _listTop;
    if (top == null) {
      return;
    }
    // One screen more on each side, for the remote and quick scrolls.
    final start = position.pixels - top;
    final first = _lineAt(start - position.viewportDimension);
    final last = _lineAt(start + 2 * position.viewportDimension) + 1;
    if (first != _first || last != _last) {
      setState(() {
        _first = first;
        _last = last;
      });
    }
  }

  /// Goes to the first unread chapter.
  Future<void> showChapters() {
    final progress = widget.progress;
    return show(progress.chapters.firstWhereOrNull((e) => !progress.isRead(e)) ?? progress.chapters.firstOrNull);
  }

  /// Brings the row of [book] into view, however far it is, and focuses it with a remote.
  Future<void> show(BookModel? book) async {
    final position = _position;
    final top = _listTop;
    if (book == null || position == null || top == null) {
      return;
    }
    setState(() {
      _target = book;
      _showFolded = _showFolded || widget.progress.foldedChapters.contains(book);
    });
    // The list has its new height after this frame.
    await WidgetsBinding.instance.endOfFrame;
    final index = _lines.indexWhere((e) => e.book == book);
    if (!mounted || index == -1) {
      return;
    }
    // A jump: an animation would build every row on its way.
    final offset = top + _tops[index] - position.viewportDimension / 3;
    position.jumpTo(offset.clamp(position.minScrollExtent, position.maxScrollExtent));
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad) {
      _targetFocus.requestFocus();
    }
  }

  Widget _line(_Line line) {
    if (line.title case final title?) {
      return _SectionTitle(title);
    }
    final book = line.book;
    if (book == null) {
      return _FoldedChaptersRow(
        count: widget.progress.foldedChapters.length,
        expanded: _showFolded,
        onTap: () => setState(() => _showFolded = !_showFolded),
      );
    }
    return BookRow(
      book: book,
      read: widget.progress.isRead(book),
      current: book == widget.progress.resume.book,
      focusNode: book == _target ? _targetFocus : null,
      onOpen: (context) => widget.onOpen(context, book),
      download: widget.downloads[book.id],
      isRepaired: widget.progress.tomeOf(book) != null,
      canOpen: widget.canOpen?.call(book) ?? true,
    );
  }

  @override
  Widget build(BuildContext context) {
    _measure();
    // Which rows are near the screen is known after the layout.
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateWindow());
    final last = _last.clamp(0, _lines.length);
    return FocusTraversalGroup(
      child: SizedBox(
        height: _tops.last,
        child: Stack(
          children: [
            for (var i = _first.clamp(0, last); i < last; i++)
              Positioned(
                key: ValueKey(_lines[i].book?.id ?? _lines[i].title ?? 'folded'),
                top: _tops[i],
                left: 0,
                right: 0,
                height: _tops[i + 1] - _tops[i],
                child: _line(_lines[i]),
              ),
          ],
        ),
      ),
    );
  }
}

/// Height of [lines] lines of [style] at the current text scale.
double _linesHeight(BuildContext context, TextStyle? style, int lines) =>
    MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 14) * (style?.height ?? 1.5) * lines;

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  static double heightOf(BuildContext context) => 28 + _linesHeight(context, Theme.of(context).textTheme.titleLarge, 1);

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.bottomStart,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(header: true, child: Text(title, maxLines: 1, style: Theme.of(context).textTheme.titleLarge)),
    ),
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
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          spacing: 12,
          children: [
            Icon(expanded ? Icons.expand_more_rounded : Icons.chevron_right_rounded),
            Expanded(
              child: Text(context.localized.bookFoldedChapters(count), maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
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
  final SyncedItem? download;
  final bool canOpen;

  /// A chapter shown under the tome it was repaired for.
  final bool isRepaired;

  const BookRow({
    required this.book,
    required this.read,
    required this.onOpen,
    this.current = false,
    this.focusNode,
    this.download,
    this.canOpen = true,
    this.isRepaired = false,
    super.key,
  });

  static const _coverHeight = 64.0;

  /// The same for every row: three lines of text at most, or the cover.
  static double heightOf(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final text = _linesHeight(context, texts.titleMedium, 2) + _linesHeight(context, texts.bodyMedium, 1) + 2;
    return (text > _coverHeight ? text : _coverHeight) + 20;
  }

  List<ItemAction> _actions(BuildContext context, WidgetRef ref) =>
      book.generateActions(context, ref, exclude: {ItemActions.openParent, ItemActions.details});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final unsupported = book.unsupportedLabel(context.localized);
    final range = isRepaired
        ? context.localized.bookRepaired
        : book.rangeLabel(context.localized, short: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone);
    final numbered = book.unit.kind != BookUnitKind.unnumbered;
    final placeholder = BookCoverPlaceholder(text: numbered ? book.unit.numberText(context.localized) : book.name);

    return Padding(
      padding: EdgeInsetsDirectional.only(top: 2, bottom: 2, start: isRepaired ? 32 : 0),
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
                child: Opacity(
                  opacity: canOpen ? 1 : 0.45,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      spacing: 12,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: SizedBox(
                            width: 44,
                            height: _coverHeight,
                            child: FladderImage(
                              image: book.getPosters?.primary,
                              placeHolder: placeholder,
                              imageErrorBuilder: (_, _, _) => placeholder,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Text(
                                book.unitTitle(context.localized),
                                maxLines: numbered ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(color: read ? muted : null),
                              ),
                              if (range != null || unsupported != null)
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(text: range),
                                      if (range != null && unsupported != null) const TextSpan(text: ' · '),
                                      TextSpan(
                                        text: unsupported,
                                        style: TextStyle(color: theme.colorScheme.error),
                                      ),
                                    ],
                                  ),
                                  maxLines: numbered ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                                ),
                            ],
                          ),
                        ),
                        if (download case final download?) BookDownloadIcon(item: download),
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
