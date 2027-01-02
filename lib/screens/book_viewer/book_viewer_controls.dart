import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_vertical_reader.dart';
import 'package:fladder/screens/book_viewer/book_viewer_chapters.dart';
import 'package:fladder/screens/book_viewer/book_viewer_edge_page.dart';
import 'package:fladder/screens/book_viewer/book_viewer_settings.dart';
import 'package:fladder/screens/shared/default_title_bar.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/size_formatting.dart';
import 'package:fladder/util/system_bars.dart';
import 'package:fladder/widgets/shared/fladder_slider.dart';
import 'package:fladder/util/books/book_labels.dart';

class BookViewController {
  bool controlsVisible = true;

  /// On the start or end page: the controls stay visible.
  bool atEdge = false;

  /// The book before was left from there.
  bool leftAtEdge = false;

  /// Set by the reader on screen.
  void Function(int page)? jumpToPage;

  /// One page, or one screen in vertical mode; 1 is forward.
  void Function(int direction)? turn;

  /// Vertical mode only.
  void Function(int direction)? scroll;
  void Function(double factor)? zoom;
  void Function(double? delta)? drag;
  void Function(double velocity)? fling;

  /// Asks again for the pages on screen that failed; false when there is none.
  bool Function()? retryPage;

  /// Around all the controls.
  final FocusNode controlsFocus = FocusNode(canRequestFocus: false, skipTraversal: true);

  /// The control a remote lands on.
  final FocusNode settingsFocus = FocusNode();

  /// Around the offer of a repaired chapter.
  final FocusNode offerFocus = FocusNode(canRequestFocus: false, skipTraversal: true);

  Object? _reader;

  void attach(
    Object reader, {
    required void Function(int page) jumpToPage,
    required void Function(int direction) turn,
    void Function(int direction)? scroll,
    void Function(double factor)? zoom,
    void Function(double? delta)? drag,
    void Function(double velocity)? fling,
    bool Function()? retry,
  }) {
    _reader = reader;
    this.jumpToPage = jumpToPage;
    this.turn = turn;
    this.scroll = scroll;
    this.zoom = zoom;
    this.drag = drag;
    this.fling = fling;
    retryPage = retry;
  }

  /// When the mode changes, the new reader is attached before the old one goes.
  void detach(Object reader) {
    if (_reader != reader) {
      return;
    }
    _reader = null;
    jumpToPage = null;
    turn = null;
    scroll = null;
    zoom = null;
    drag = null;
    fling = null;
    retryPage = null;
  }

  void dispose() {
    controlsFocus.dispose();
    offerFocus.dispose();
    settingsFocus.dispose();
    visibilityChanged.dispose();
  }

  late ValueNotifier<bool> visibilityChanged = ValueNotifier(controlsVisible);

  void toggleControls({bool? value}) {
    controlsVisible = value ?? !controlsVisible;
    visibilityChanged.value = controlsVisible;
  }
}

class BookViewerControls extends ConsumerStatefulWidget {
  final StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider;
  final BookViewController viewController;
  final void Function(BookModel book) onOpenBook;
  const BookViewerControls({required this.provider, required this.viewController, required this.onOpenBook, super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _BookViewerControlsState();
}

class _BookViewerControlsState extends ConsumerState<BookViewerControls> {
  late final BookViewController viewController = widget.viewController;

  late final double topPadding = MediaQuery.of(context).viewPadding.top;
  late final double bottomPadding = MediaQuery.of(context).viewPadding.bottom;

  bool showControls = true;
  void toggleControls({bool? value}) {
    setState(() {
      showControls = value ?? !showControls;
    });
    SystemChrome.setEnabledSystemUIMode(!showControls ? SystemUiMode.leanBack : SystemUiMode.edgeToEdge, overlays: []);
    setBarIcons(Brightness.light);
  }

  /// Given back when the reader closes, whatever its own colours.
  late Brightness _appBarIcons;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _appBarIcons = ref.read(clientSettingsProvider).statusBarBrightness(context);
  }

  @override
  void initState() {
    super.initState();
    setBarIcons(Brightness.light);
    WakelockPlus.enable();
    viewController.visibilityChanged.addListener(_onVisibility);
  }

  void _onVisibility() => toggleControls(value: viewController.controlsVisible);

  @override
  void dispose() {
    viewController.visibilityChanged.removeListener(_onVisibility);
    WakelockPlus.disable();
    if (!kIsWeb) {
      ScreenBrightness().resetApplicationScreenBrightness();
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge, overlays: []);
    setBarIcons(_appBarIcons);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final details = ref.watch(widget.provider);
    final mode = ref.watch(currentBookReadingModeProvider);
    final bookViewerSettings = ref.watch(bookViewerSettingsProvider).copyWith(readDirection: mode.direction);
    final letsThrough =
        bookViewerSettings.tapSides && mode == BookReadingMode.vertical && BookVerticalReader.isTouchScreen;
    final chapters = details.chapters;
    final bookViewerDetails = ref.watch(bookViewerProvider);
    final currentPage = bookViewerDetails.currentPage;
    const overlayColor = Colors.black;
    final l10n = context.localized;
    final book = bookViewerDetails.book;
    final previousChapter = book == null ? null : details.previousChapter(book);
    final nextChapter = book == null ? null : details.nextChapter(book);
    final colors = Theme.of(context).colorScheme;

    final double leftPadding = MediaQuery.of(context).viewPadding.left;
    final double rightPadding = MediaQuery.of(context).viewPadding.right;

    // Said here too: the page behind the reader is still drawn, and would give the bars its own colour at each frame.
    return AnnotatedRegion(
      value: barStyle(Brightness.light),
      child: IconButtonTheme(
        data: IconButtonThemeData(style: ButtonStyle(side: focusedBorder(colors.onSurface))),
        child: Stack(
          children: [
            HiddenControls(
              hidden: !showControls,
              focusNode: viewController.controlsFocus,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 500),
                opacity: showControls ? 1 : 0,
                // The thumb starts where the bars are. Only what they cover, and only up and down.
                child: GestureDetector(
                  onVerticalDragStart: mode == BookReadingMode.vertical ? (_) => viewController.drag?.call(null) : null,
                  onVerticalDragUpdate: mode == BookReadingMode.vertical
                      ? (details) => viewController.drag?.call(details.delta.dy)
                      : null,
                  onVerticalDragEnd: mode == BookReadingMode.vertical
                      ? (details) => viewController.fling?.call(details.velocity.pixelsPerSecond.dy)
                      : null,
                  child: Stack(
                    children: [
                      _Bar(
                        letsThrough: letsThrough,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          // The page must not show through the title.
                          stops: const [0, 0.75, 1],
                          colors: [
                            overlayColor.withValues(alpha: 0.95),
                            overlayColor.withValues(alpha: 0.85),
                            overlayColor.withValues(alpha: 0),
                          ],
                        ),
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: topPadding,
                            left: leftPadding,
                            right: rightPadding,
                          ).copyWith(bottom: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (AdaptiveLayout.of(context).isDesktop)
                                const Flexible(child: DefaultTitleBar(height: 50, brightness: Brightness.dark)),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const BackButton(),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: IgnorePointer(
                                      ignoring: letsThrough,
                                      child: Text(
                                        bookViewerDetails.book?.seriesUnitTitle(l10n) ?? "",
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context).textTheme.titleLarge,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                ],
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                      if (!bookViewerDetails.loading) ...{
                        if (bookViewerDetails.book != null && bookViewerDetails.pages.isNotEmpty) ...{
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: _Bar(
                              letsThrough: letsThrough,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  overlayColor.withValues(alpha: 0),
                                  overlayColor.withValues(alpha: 0.65),
                                  overlayColor.withValues(alpha: 1),
                                ],
                              ),
                              child: Padding(
                                padding: EdgeInsets.only(
                                  bottom: bottomPadding,
                                  left: leftPadding,
                                  right: rightPadding,
                                ).copyWith(top: 16, bottom: 16),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(height: 30),
                                    // Missing the slider or a greyed button must not move the book.
                                    GestureDetector(
                                      excludeFromSemantics: true,
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {},
                                      child: Row(
                                        children: [
                                          const SizedBox(width: 8),
                                          Tooltip(
                                            message: bookViewerSettings.readDirection == ReadDirection.leftToRight
                                                ? previousChapter != null
                                                      ? l10n.bookReaderOpenBook(previousChapter.unitTitle(l10n))
                                                      : ""
                                                : nextChapter != null
                                                ? l10n.bookReaderOpenBook(nextChapter.unitTitle(l10n))
                                                : "",
                                            child: IconButton.filled(
                                              onPressed: bookViewerSettings.readDirection == ReadDirection.leftToRight
                                                  ? previousChapter != null
                                                        ? () => widget.onOpenBook(previousChapter)
                                                        : null
                                                  : nextChapter != null
                                                  ? () => widget.onOpenBook(nextChapter)
                                                  : null,
                                              icon: const Icon(IconsaxPlusLinear.backward),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: Colors.black.withValues(alpha: 0.7),
                                                borderRadius: BorderRadius.circular(60),
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 24),
                                                child: Row(
                                                  children: [
                                                    if (bookViewerSettings.readDirection == ReadDirection.leftToRight)
                                                      ...controls(currentPage, bookViewerSettings, bookViewerDetails)
                                                    else
                                                      ...controls(
                                                        currentPage,
                                                        bookViewerSettings,
                                                        bookViewerDetails,
                                                      ).reversed,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Tooltip(
                                            message: bookViewerSettings.readDirection == ReadDirection.leftToRight
                                                ? nextChapter != null
                                                      ? l10n.bookReaderOpenBook(nextChapter.unitTitle(l10n))
                                                      : ""
                                                : previousChapter != null
                                                ? l10n.bookReaderOpenBook(previousChapter.unitTitle(l10n))
                                                : "",
                                            child: IconButton.filled(
                                              onPressed: bookViewerSettings.readDirection == ReadDirection.leftToRight
                                                  ? nextChapter != null
                                                        ? () => widget.onOpenBook(nextChapter)
                                                        : null
                                                  : previousChapter != null
                                                  ? () => widget.onOpenBook(previousChapter)
                                                  : null,
                                              icon: const Icon(IconsaxPlusLinear.forward),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      mainAxisSize: MainAxisSize.max,
                                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                      children: [
                                        Transform.flip(
                                          flipX: bookViewerSettings.readDirection == ReadDirection.rightToLeft,
                                          child: IconButton(
                                            tooltip: l10n.bookReaderFirstPage,
                                            onPressed: () => viewController.jumpToPage?.call(1),
                                            icon: const Icon(Icons.first_page_rounded),
                                          ),
                                        ),
                                        if (mode == BookReadingMode.vertical) ...[
                                          IconButton(
                                            tooltip: l10n.bookReaderZoomOut,
                                            onPressed: () => viewController.zoom?.call(1 / 1.2),
                                            icon: const Icon(IconsaxPlusLinear.search_zoom_out),
                                          ),
                                          IconButton(
                                            tooltip: l10n.bookReaderZoomIn,
                                            onPressed: () => viewController.zoom?.call(1.2),
                                            icon: const Icon(IconsaxPlusLinear.search_zoom_in),
                                          ),
                                        ],
                                        IconButton(
                                          tooltip: l10n.bookReaderSettings,
                                          focusNode: viewController.settingsFocus,
                                          onPressed: () {
                                            showBookViewerSettings(context);
                                          },
                                          icon: const Icon(IconsaxPlusLinear.setting_2),
                                        ),
                                        IconButton(
                                          tooltip: l10n.bookReaderBooks,
                                          onPressed: chapters.length > 1
                                              ? () {
                                                  showBookViewerChapters(
                                                    context,
                                                    widget.provider,
                                                    onPressed: (book) async {
                                                      Navigator.of(context).pop();
                                                      widget.onOpenBook(book);
                                                    },
                                                  );
                                                }
                                              : () => FladderSnack.show(l10n.bookReaderNoOtherBooks, context: context),
                                          icon: const Icon(Icons.format_list_bulleted_rounded),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        },
                      },
                    ],
                  ),
                ),
              ),
            ),
            if (bookViewerDetails.loading) Center(child: BookLoading(details: bookViewerDetails)),
          ],
        ),
      ),
    );
  }

  List<Widget> controls(int currentPage, BookViewerSettingsModel bookViewerSettings, BookViewerModel details) {
    final clampedCurrentPage = currentPage.clamp(1, details.pages.length);
    return [
      const SizedBox(width: 6),
      Text(
        (currentPage.clamp(1, details.pages.length)).toInt().toString().padLeft(1).padRight(1),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      Flexible(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          // A webtoon chapter can be a single page: nothing to slide.
          child: details.pages.length < 2
              ? const SizedBox(height: 40)
              : Transform.flip(
                  flipX: bookViewerSettings.readDirection == ReadDirection.rightToLeft,
                  child: SizedBox(
                    height: 40,
                    child: FladderSlider(
                      value: clampedCurrentPage.toDouble(),
                      divisions: details.pages.length - 1,
                      min: 1,
                      max: details.pages.length.toDouble(),
                      onChangeEnd: (value) => viewController.jumpToPage?.call(value.round()),
                      onChanged: (value) => ref.read(bookViewerProvider.notifier).setPage(value),
                    ),
                  ),
                ),
        ),
      ),
      Text(
        details.pages.length.toString().padLeft(1).padRight(1),
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ];
  }
}

/// The background of a bar. When it [letsThrough] the fingers, only its buttons stop them: the strip moves on a tap
/// there, and the button of its end page can be under it.
class _Bar extends StatelessWidget {
  const _Bar({required this.letsThrough, required this.gradient, required this.child});

  final bool letsThrough;
  final Gradient gradient;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            ignoring: letsThrough,
            child: DecoratedBox(decoration: BoxDecoration(gradient: gradient)),
          ),
        ),
        child,
      ],
    );
  }
}

/// Hidden controls take neither taps nor the remote's focus.
class HiddenControls extends StatelessWidget {
  const HiddenControls({required this.hidden, required this.focusNode, required this.child, super.key});

  final bool hidden;
  final FocusNode focusNode;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: hidden,
    child: ExcludeFocus(
      excluding: hidden,
      child: Focus(focusNode: focusNode, canRequestFocus: false, skipTraversal: true, child: child),
    ),
  );
}

/// What is being opened, and how far the download is.
class BookLoading extends StatelessWidget {
  const BookLoading({required this.details, super.key});

  final BookViewerModel details;

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final download = details.download;
    final total = download?.total;
    final fraction = download == null || total == null || total == 0 ? null : download.received / total;
    final received = download?.received.localizedByteFormat(l10n);
    return Card(
      margin: const EdgeInsets.all(24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: [
                if (details.book case final book?)
                  Flexible(
                    child: Text('${l10n.loading} ${book.seriesUnitTitle(l10n)}', style: theme.textTheme.titleMedium),
                  ),
                CircularProgressIndicator(value: fraction, strokeCap: StrokeCap.round),
              ],
            ),
            if (received != null)
              Text(
                fraction == null
                    ? received
                    : l10n.bookDownloadProgress(
                        received,
                        total.localizedByteFormat(l10n)!,
                        NumberFormat.percentPattern(l10n.localeName).format(fraction),
                      ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
          ],
        ),
      ),
    );
  }
}
