import 'dart:async';
import 'dart:developer';

import 'package:extended_image/extended_image.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_vertical_reader.dart';
import 'package:fladder/screens/book_viewer/book_viewer_chapters.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/screens/book_viewer/book_viewer_edge_page.dart';
import 'package:fladder/screens/book_viewer/book_viewer_keys.dart';
import 'package:fladder/screens/book_viewer/book_viewer_reader.dart';
import 'package:fladder/screens/book_viewer/book_viewer_texts.dart';
import 'package:fladder/screens/epub_reader/epub_reader_screen.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/themes_data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Returns when the reader is closed and the position saved. The book is opened by [BookViewerNotifier.fetchBook].
Future<void> openBookViewer(
  BuildContext context,
  StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final notifier = container.read(bookViewerProvider.notifier);
  // The series outlives this screen when the EPUB reader takes over.
  final series = container.listen(provider, (_, _) {});
  try {
    // The reader closes with a book when the next one needs the EPUB reader.
    final next = await showDialog<BookModel>(
      context: context,
      useRootNavigator: true,
      useSafeArea: false,
      builder: (context) => Dialog.fullscreen(child: BookViewerScreen(provider: provider)),
    );
    final saved = notifier.stopPlayback();
    if (next != null) {
      final current = await container.read(currentBookProvider)(next);
      if (context.mounted) {
        await openEpubReader(context, book: current, provider: provider);
      }
    }
    await saved;
  } finally {
    series.close();
  }
}

class BookViewerScreen extends ConsumerStatefulWidget {
  final StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider;
  const BookViewerScreen({required this.provider, super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _BookViewerScreenState();
}

class _BookViewerScreenState extends ConsumerState<BookViewerScreen> {
  late final BookViewController viewController = BookViewController();
  late final BookViewerNotifier notifier = ref.read(bookViewerProvider.notifier);
  late final AppLifecycleListener lifecycle;
  final FocusNode nextFocus = FocusNode();
  final FocusNode previousFocus = FocusNode();
  final FocusNode errorFocus = FocusNode();

  /// Kept from one book to the next.
  late double stripZoom = ref.read(bookViewerSettingsProvider).stripWidth;

  late double lastScale = switch (ref.read(bookViewerSettingsProvider).initZoomState) {
    InitZoomState.contained => 1.0,
    InitZoomState.covered => 1.75,
  };

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onHide: notifier.saveProgress);
    viewController.visibilityChanged.addListener(rebuild);
    viewController.controlsFocus.addListener(rebuild);
    Future.microtask(() => ref.read(bookViewerSettingsProvider.notifier).setSavedBrightness());
  }

  @override
  void dispose() {
    lifecycle.dispose();
    nextFocus.dispose();
    previousFocus.dispose();
    errorFocus.dispose();
    // Providers can't change while the tree is being torn down.
    Future.microtask(notifier.release);
    viewController.dispose();
    super.dispose();
  }

  /// [PopScope] depends on where the focus is.
  void rebuild() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookViewerDetails = ref.watch(bookViewerProvider);
    final pages = bookViewerDetails.pages;
    final book = bookViewerDetails.book;
    final mode = ref.watch(currentBookReadingModeProvider);
    final bookViewSettings = ref.watch(bookViewerSettingsProvider).copyWith(readDirection: mode.direction);
    final details = ref.watch(widget.provider);
    final nextBook = book == null ? null : details.nextChapter(book);
    final onChoose = book != null && nextBook == null && details.chooseNext(book) ? chooseChapter : null;
    final remote = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;
    return Theme(
      data: ThemesData.of(context).dark,
      child: PopScope(
        // A remote leaves the controls first: nothing else hides them.
        canPop: !(remote && viewController.controlsVisible && viewController.controlsFocus.hasFocus),
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) {
            viewController.toggleControls(value: false);
          }
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: BookViewerKeys(
            viewController: viewController,
            mode: mode,
            errorFocus: bookViewerDetails.error == null ? null : errorFocus,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (pages.isNotEmpty)
                  if (mode == BookReadingMode.vertical)
                    BookVerticalReader(
                      key: ObjectKey(pages),
                      pages: pages,
                      initialPage: bookViewerDetails.currentPage,
                      initialFraction: notifier.fractionAt(bookViewerDetails.currentPage),
                      initialZoom: stripZoom,
                      viewController: viewController,
                      onPageChanged: (page) => notifier.updatePlayback(page, scrolling: true),
                      onScrolled: notifier.scrolledTo,
                      onEndVisible: onEdge,
                      onZoomChanged: (zoom) {
                        stripZoom = zoom;
                        ref
                            .read(bookViewerSettingsProvider.notifier)
                            .update((state) => state.copyWith(stripWidth: zoom));
                      },
                      endPage: BookViewerEdgePage(
                        atEnd: true,
                        book: book,
                        neighbour: nextBook,
                        onChoose: onChoose,
                        onOpen: openBook,
                        focusNode: nextFocus,
                      ),
                    )
                  else
                    _PagedReader(
                      key: ObjectKey(pages),
                      details: bookViewerDetails,
                      settings: bookViewSettings,
                      viewController: viewController,
                      previousBook: book == null ? null : details.previousChapter(book),
                      nextBook: nextBook,
                      onChoose: onChoose,
                      nextFocus: nextFocus,
                      previousFocus: previousFocus,
                      lastScale: () => lastScale,
                      newScale: (value) => lastScale = value,
                      onPageChanged: (page) {
                        onEdge(page == 0 || page > pages.length, atEnd: page > pages.length);
                        notifier.updatePlayback(page);
                      },
                      onOpen: openBook,
                    ),
                BookViewerControls(provider: widget.provider, viewController: viewController, onOpenBook: openBook),
                if (bookViewerDetails.error case final error?)
                  _BookViewerError(text: bookErrorText(context.localized, error, book), focusNode: errorFocus),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The controls show on the start and end pages, and a remote lands on the book before or after.
  void onEdge(bool atEdge, {bool atEnd = true}) {
    if (viewController.atEdge == atEdge) {
      return;
    }
    viewController.atEdge = atEdge;
    viewController.toggleControls(value: atEdge);
    if (AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad) {
      return;
    }
    if (atEdge) {
      final button = atEnd ? nextFocus : previousFocus;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && button.context != null) {
          button.requestFocus();
        }
      });
    } else {
      for (final button in [nextFocus, previousFocus]) {
        if (button.hasFocus) {
          button.unfocus();
        }
      }
    }
  }

  void openBook(BookModel book) {
    if (book.format == BookFormat.epub) {
      Navigator.of(context).pop(book);
      return;
    }
    viewController.atEdge = false;
    unawaited(openAndRefresh(book));
  }

  /// Then what was just read is known, for the next "next".
  Future<void> openAndRefresh(BookModel book) async {
    await notifier.fetchBook(book, series: ref.read(widget.provider).chapters);
    if (!mounted) {
      return;
    }
    try {
      await ref.read(widget.provider.notifier).fetchDetails(book);
    } catch (e) {
      log('Unable to refresh the series: $e');
    }
  }

  void chooseChapter() => showBookViewerChapters(
    context,
    widget.provider,
    chaptersOnly: true,
    onPressed: (book) {
      Navigator.of(context).pop();
      openBook(book);
    },
  );
}

class _BookViewerError extends StatelessWidget {
  const _BookViewerError({required this.text, required this.focusNode});

  final String text;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 24,
          children: [
            Icon(Icons.menu_book_rounded, size: 48, color: colors.error),
            Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            FilledButton(
              focusNode: focusNode,
              style: ButtonStyle(side: focusedBorder(colors.onSurface)),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.localized.goBack),
            ),
          ],
        ),
      ),
    );
  }
}

class _PagedReader extends StatefulWidget {
  const _PagedReader({
    required this.details,
    required this.settings,
    required this.viewController,
    required this.previousBook,
    required this.nextBook,
    required this.onChoose,
    required this.nextFocus,
    required this.previousFocus,
    required this.lastScale,
    required this.newScale,
    required this.onPageChanged,
    required this.onOpen,
    super.key,
  });

  final BookViewerModel details;
  final BookViewerSettingsModel settings;
  final BookViewController viewController;
  final BookModel? previousBook;
  final BookModel? nextBook;
  final VoidCallback? onChoose;
  final FocusNode nextFocus;
  final FocusNode previousFocus;
  final double Function() lastScale;
  final void Function(double value) newScale;
  final void Function(int page) onPageChanged;
  final void Function(BookModel book) onOpen;

  @override
  State<_PagedReader> createState() => _PagedReaderState();
}

class _PagedReaderState extends State<_PagedReader> {
  /// Page an animated turn is going to, so that quick presses add up instead of being lost.
  int? target;
  final Duration pageAnimDuration = const Duration(milliseconds: 125);
  final Curve pageAnimCurve = Curves.easeInCubic;
  late final ExtendedPageController extendedController = ExtendedPageController(
    initialPage: widget.details.currentPage,
  );

  @override
  void initState() {
    super.initState();
    widget.viewController.attach(this, jumpToPage: extendedController.jumpToPage, turn: turn);
  }

  @override
  void dispose() {
    widget.viewController.detach(this);
    extendedController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.details.pages;
    final bookViewSettings = widget.settings;
    return ExtendedImageGesturePageView.builder(
      itemCount: pages.length + 2,
      controller: extendedController,
      canScrollPage: (gestureDetails) {
        return bookViewSettings.disableScrollOnZoom
            ? gestureDetails != null
                  ? !(gestureDetails.totalScale! > 1.0)
                  : true
            : true;
      },
      onPageChanged: widget.onPageChanged,
      reverse: bookViewSettings.readDirection == ReadDirection.rightToLeft,
      itemBuilder: (context, index) {
        if (pages.length + 1 == index || index == 0) {
          final atEnd = index > pages.length;
          return BookViewerEdgePage(
            atEnd: atEnd,
            book: widget.details.book,
            neighbour: atEnd ? widget.nextBook : widget.previousBook,
            onChoose: atEnd ? widget.onChoose : null,
            onOpen: widget.onOpen,
            focusNode: atEnd ? widget.nextFocus : widget.previousFocus,
          );
        } else {
          return BookViewerReader(
            index: index,
            pages: pages,
            bookViewSettings: bookViewSettings,
            previousPage: () => turn(-1),
            nextPage: () => turn(1),
            viewController: widget.viewController,
            lastScale: widget.lastScale(),
            newScale: widget.newScale,
          );
        }
      },
    );
  }

  void turn(int direction) {
    if (!extendedController.hasClients) {
      return;
    }
    final from = target ?? extendedController.page!.round();
    final page = (from + direction).clamp(0, widget.details.pages.length + 1);
    target = page;
    extendedController.animateToPage(page, duration: pageAnimDuration, curve: pageAnimCurve).whenComplete(() {
      if (target == page) {
        target = null;
      }
    });
  }
}
