import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/models/books/epub/epub_content.dart';
import 'package:fladder/models/books/epub/epub_progress.dart';
import 'package:fladder/models/books/epub/epub_reader_settings.dart';
import 'package:fladder/providers/epub_reader_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/screens/epub_reader/epub_reader_controls.dart';
import 'package:fladder/screens/epub_reader/epub_section_view.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/media/external_urls.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/item_base_model/play_item_helpers.dart';
import 'package:fladder/util/books/book_labels.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/system_bars.dart';
import 'package:fladder/util/themes_data.dart';
import 'package:fladder/widgets/shared/back_intent_dpad.dart';

/// Opens the EPUB reader and returns when it closes. [provider] is the series, for the next and previous books.
Future<void> openEpubReader(
  BuildContext context, {
  required BookModel book,
  required StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider,
  bool fromStart = false,
}) async {
  // Outlives the screen, so that the last position is saved before the caller refreshes.
  final progress = ProviderScope.containerOf(
    context,
    listen: false,
  ).listen(epubProgressProvider(book.id, book.isReread), (_, _) {});
  try {
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: false,
      builder: (_) => Dialog.fullscreen(
        child: EpubReaderScreen(
          book: book,
          provider: provider,
          progress: progress.read(),
          fromStart: fromStart,
          opener: context,
        ),
      ),
    );
    await progress.read().flush().timeout(const Duration(seconds: 5), onTimeout: () {});
  } finally {
    progress.close();
  }
}

class EpubReaderScreen extends ConsumerStatefulWidget {
  final BookModel book;
  final StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider;
  final EpubProgress progress;
  final bool fromStart;

  /// Context the reader was opened from: refreshed again when the next book, opened from here, closes.
  final BuildContext opener;

  const EpubReaderScreen({
    required this.book,
    required this.provider,
    required this.progress,
    required this.opener,
    this.fromStart = false,
    super.key,
  });

  @override
  ConsumerState<EpubReaderScreen> createState() => _EpubReaderScreenState();
}

class _EpubReaderScreenState extends ConsumerState<EpubReaderScreen> {
  /// Given back when the reader closes. A next book sets its own again.
  late Brightness _appBarIcons;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _appBarIcons = ref.read(clientSettingsProvider).statusBarBrightness(context);
  }

  @override
  void dispose() {
    setBarIcons(_appBarIcons);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final EpubReaderScreen(:book, :provider, :progress, :fromStart, :opener) = widget;
    final colors = ref.watch(epubReaderPreferencesProvider.select((value) => value.colors));
    final themes = ThemesData.of(context);
    final base = colors == EpubColors.dark ? themes.dark : themes.light;
    final (page, text) = switch (colors) {
      EpubColors.light => (const Color(0xFFFFFFFF), const Color(0xFF1C1B1F)),
      EpubColors.dark => (const Color(0xFF121212), const Color(0xFFDEDEDE)),
      EpubColors.sepia => (const Color(0xFFF5EBD7), const Color(0xFF43331F)),
    };
    final scheme = base.colorScheme.copyWith(
      surface: page,
      onSurface: text,
      surfaceContainer: Color.lerp(page, text, 0.06),
      surfaceContainerLow: Color.lerp(page, text, 0.04),
      surfaceContainerHighest: Color.lerp(page, text, 0.14),
    );
    final file = ref.watch(epubFileProvider(book.id));
    return Theme(
      data: base.copyWith(
        colorScheme: scheme,
        scaffoldBackgroundColor: page,
        textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
      ),
      child: AnnotatedRegion(
        value: barStyle(colors == EpubColors.dark ? Brightness.light : Brightness.dark),
        child: Scaffold(
          backgroundColor: page,
          body: switch (file) {
            AsyncData(:final value) => _Reader(
              file: value,
              book: book,
              provider: provider,
              progress: progress,
              fromStart: fromStart,
              opener: opener,
            ),
            AsyncError(:final error) when !file.isLoading => _Failure(
              error: error,
              onRetry: () => ref.invalidate(epubFileProvider(book.id)),
            ),
            _ => _Loading(title: book.seriesUnitTitle(context.localized)),
          },
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  final String title;
  const _Loading({required this.title});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          const Padding(padding: EdgeInsets.all(8), child: BackButton()),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(strokeCap: StrokeCap.round),
                  const SizedBox(height: 24),
                  Text(
                    '${context.localized.loading} $title',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const _Failure({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final problem = switch (error) {
      EpubException(:final problem) => problem,
      _ => null,
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.menu_book_rounded, size: 48),
            const SizedBox(height: 16),
            Text(
              switch (problem) {
                EpubProblem.protected => l10n.bookEpubProtected,
                EpubProblem.broken => l10n.bookEpubBroken,
                EpubProblem.forbidden => l10n.bookEpubForbidden,
                EpubProblem.offline => l10n.bookOfflineNotOnDevice,
                null => l10n.bookEpubDownloadError,
              },
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                // The file won't get better: only a failed download can be tried again.
                if (problem == null) FilledButton(autofocus: true, onPressed: onRetry, child: Text(l10n.retry)),
                FilledButton.tonal(
                  autofocus: problem != null,
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: Text(l10n.close),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Reader extends ConsumerStatefulWidget {
  final EpubFile file;
  final BookModel book;
  final StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider;
  final EpubProgress progress;
  final bool fromStart;
  final BuildContext opener;
  const _Reader({
    required this.file,
    required this.book,
    required this.provider,
    required this.progress,
    required this.fromStart,
    required this.opener,
  });

  @override
  ConsumerState<_Reader> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<_Reader> {
  late final EpubBook _book = widget.file.book;
  late EpubLocation _location = widget.fromStart
      ? const EpubLocation(0, 0)
      : _book.locationAt(widget.book.epubFraction);

  /// Where the section view opens; it then moves on its own and [_location] follows.
  late EpubLocation _opened = _location;
  var _view = GlobalKey<EpubSectionViewState>();

  /// The section was reached by reading on, not through a link or at opening: its end counts as read.
  bool _readInto = false;
  bool _atEnd = false;

  /// Places left by following a link.
  final _history = <EpubLocation>[];

  /// A note is being looked at: the reading position is still the place it was opened from.
  bool _note = false;

  late final _status = ValueNotifier<EpubReadingStatus>((
    fraction: _book.fractionOf(_location),
    tocIndex: _book.tocIndexAt(_location),
  ));

  final _node = FocusNode(debugLabel: 'epub reader', skipTraversal: true);
  final _firstControl = FocusNode();
  final _endButton = FocusNode();
  final _returnButton = FocusNode();
  bool? _controls;
  bool _controlsFocused = false;
  double? _width;
  bool _screenHeld = false;
  late final AppLifecycleListener _lifecycle;

  bool get _isLastSection => _location.section == _book.sections.length - 1;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: widget.progress.flush, onDetach: widget.progress.flush);
    _screenHeld = true;
    WakelockPlus.enable();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Shown when a book is started. Later they would cover the line to resume at, and with a remote the arrows would move
    // between the buttons instead of scrolling.
    _controls ??= _location == const EpubLocation(0, 0) && AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad;
  }

  @override
  void dispose() {
    _releaseScreen();
    _lifecycle.dispose();
    _status.dispose();
    _node.dispose();
    _firstControl.dispose();
    _endButton.dispose();
    _returnButton.dispose();
    super.dispose();
  }

  /// Gives back the sleep timer and the system bars, once: the next book may already hold them.
  void _releaseScreen() {
    if (_screenHeld) {
      _screenHeld = false;
      WakelockPlus.disable();
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge, overlays: []);
    }
  }

  void _showControls(bool visible, {bool focus = false}) {
    if (_controls != visible) {
      setState(() => _controls = visible);
      SystemChrome.setEnabledSystemUIMode(visible ? SystemUiMode.edgeToEdge : SystemUiMode.leanBack, overlays: []);
    }
    if (!visible) {
      _node.requestFocus();
    } else if (focus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _firstControl.requestFocus();
        }
      });
      // Nothing else draws a frame when they were already there.
      WidgetsBinding.instance.ensureVisualUpdate();
    }
  }

  void _go(EpubLocation location, {bool reading = false, bool note = false}) {
    setState(() {
      _location = location;
      _opened = location;
      _view = GlobalKey();
      _readInto = reading;
      _note = note;
      _atEnd = false;
    });
    if (!note) {
      widget.progress.moved(_book.fractionOf(location));
    }
  }

  /// Same place, laid out again.
  void _reopen() => setState(() {
    _opened = _location;
    _view = GlobalKey();
    _atEnd = false;
  });

  /// Next section. At the end of the text, someone who [isScrolling] is offered the next book before the notes and licence.
  void _next({bool isScrolling = false}) {
    if (isScrolling && _note) {
      _focusButton(_returnButton);
    } else if (!_isLastSection && !(isScrolling && _location.section == _book.bodyEnd)) {
      _forgetLinks();
      _go(EpubLocation(_location.section + 1, 0), reading: true);
    } else if (_atEnd) {
      _focusButton(_note ? _returnButton : _endButton);
    } else if (_view.currentState case final view?) {
      // No section left: go on by a page, not straight to the end, which would mark the book as read.
      view.scrollBy(view.pageHeight * 0.85);
    }
  }

  void _previous() {
    _forgetLinks();
    _go(EpubLocation(_location.section > 0 ? _location.section - 1 : 0, 0));
  }

  /// Reading on after a link. The way back from a note stays for one more section, in case it was a slip.
  void _forgetLinks() {
    if (!_note) {
      _history.clear();
    }
  }

  void _focusButton(FocusNode button) {
    _showControls(false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && button.context != null) {
        button.requestFocus();
        Scrollable.maybeOf(button.context!)?.position.ensureVisible(
          button.context!.findRenderObject()!,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _onPosition(int offset, {required bool atEnd, required bool moved}) {
    final location = EpubLocation(_location.section, offset);
    _location = location;
    _atEnd = atEnd;
    final isOver = atEnd && _isLastSection;
    final fraction = isOver ? 1.0 : _book.fractionOf(location);
    _status.value = (fraction: fraction, tocIndex: _book.tocIndexAt(location));
    if (_note && !(moved && _hasLeftNote(location))) {
      return;
    }
    // The end of the text counts, or the last page for whoever read up to it: opening the notes from the contents doesn't.
    if ((atEnd && location.section == _book.bodyEnd && (moved || _readInto)) || (isOver && _readInto)) {
      widget.progress.finish();
    } else if (moved) {
      widget.progress.moved(fraction);
    }
  }

  /// Characters read on from a note before it is taken for ordinary reading.
  static const _noteLength = 6000;

  /// The user went back to the text by scrolling, or is reading on from where a link led.
  bool _hasLeftNote(EpubLocation location) {
    final left = _history.last;
    final isBack = location.section == left.section && location.offset <= left.offset + 200;
    final isReading = !_book.sections[location.section].isBackMatter && location.offset > _opened.offset + _noteLength;
    if (isBack || isReading) {
      setState(() {
        _note = false;
        if (isBack) {
          _history.removeLast();
        }
      });
    }
    return isBack || isReading;
  }

  void _return() => _go(_history.removeLast(), note: false);

  void _openLink(String url) {
    final target = parseEpubUrl(url);
    if (target == null) {
      FladderSnack.show(
        context.localized.bookEpubExternalLink(url),
        context: context,
        actionLabel: context.localized.bookEpubOpenLink,
        onActionPressed: () => launchUrl(context, url),
      );
      return;
    }
    final location = _book.resolve(target.path, target.anchor);
    if (location == null) {
      return;
    }
    _showControls(false);
    if (_note && location.section == _history.last.section && location <= _location) {
      // The link back at the end of a note: to the very line that was left.
      _return();
      return;
    }
    final isBackMatter =
        _book.sections[location.section].isBackMatter && !_book.sections[_location.section].isBackMatter;
    // From one note to another, the place to come back to stays the same.
    if (!_note) {
      _history.add(_location);
    }
    _go(location, note: _note || isBackMatter || (target.isNote && _location <= location));
  }

  void _openNext(BookModel next) {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    _releaseScreen();
    next.play(context, ref, provider: widget.provider, parentContext: widget.opener);
    // The next reader is above this one by now: leaving that one must not come back here.
    if (route != null) {
      navigator.removeRoute(route);
    }
  }

  /// The page behind takes the focus when the first arrow key turns the mouse mode into the remote mode, and some of its
  /// rows ask for it twice. Answering at once would go on forever, so let it settle first.
  void _takeFocusBack() {
    final binding = WidgetsBinding.instance;
    // Those rows ask again at the end of the next frame: answer at the end of the one after.
    binding.addPostFrameCallback((_) {
      binding.addPostFrameCallback((_) {
        if (mounted && !_node.hasFocus && (ModalRoute.of(context)?.isCurrent ?? true)) {
          _node.requestFocus();
        }
      });
      binding.scheduleFrame();
    });
    binding.scheduleFrame();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (backKeys.contains(key)) {
      if (event is KeyDownEvent) {
        Navigator.of(context).maybePop();
      }
      return KeyEventResult.handled;
    }
    if (!_node.hasPrimaryFocus) {
      // On a button. From the end of the book, up goes back to the text.
      if ((_endButton.hasFocus || _returnButton.hasFocus) && key == LogicalKeyboardKey.arrowUp) {
        _node.requestFocus();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    final view = _view.currentState;
    if (view == null) {
      return KeyEventResult.ignored;
    }
    final isPress = event is KeyDownEvent;
    switch (key) {
      case LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.pageDown || LogicalKeyboardKey.space:
        final step = key == LogicalKeyboardKey.arrowDown ? 0.25 : 0.85;
        _showControls(false);
        // A held key stops at the end of the section.
        if (!view.scrollBy(view.pageHeight * step) && isPress) {
          _next(isScrolling: true);
        }
      case LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.pageUp:
        view.scrollBy(-view.pageHeight * (key == LogicalKeyboardKey.arrowUp ? 0.25 : 0.85));
      case LogicalKeyboardKey.arrowRight:
        if (isPress) {
          _next();
        }
      case LogicalKeyboardKey.arrowLeft:
        if (isPress) {
          _previous();
        }
      case LogicalKeyboardKey.select || LogicalKeyboardKey.enter || LogicalKeyboardKey.gameButtonA:
        if (isPress) {
          _showControls(true, focus: true);
        }
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  BookModel? get _nextBook {
    final series = ref.watch(widget.provider);
    // Asking for the book after an unknown one returns the first.
    return series.chapters.contains(widget.book) ? series.nextChapter(widget.book) : null;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(epubReaderPreferencesProvider);
    ref.listen(epubReaderPreferencesProvider, (previous, next) {
      if (previous?.fontSize != next.fontSize || previous?.margins != next.margins) {
        _reopen();
      }
    });
    final isTelevision = AdaptiveLayout.viewSizeOf(context) == ViewSize.television;
    final visible = _controls ?? true;

    return PopScope(
      canPop: !_controlsFocused,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _showControls(false);
        }
      },
      child: Focus(
        focusNode: _node,
        autofocus: true,
        onKeyEvent: _onKey,
        onFocusChange: (hasFocus) {
          if (!hasFocus) {
            _takeFocusBack();
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeFocus(
              excluding: _controlsFocused,
              child: SafeArea(
                bottom: false,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _showControls(!visible),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      _keepPlaceAt(constraints.maxWidth);
                      return NotificationListener<UserScrollNotification>(
                        onNotification: (notification) {
                          if (notification.direction == ScrollDirection.reverse && visible) {
                            _showControls(false);
                          }
                          return false;
                        },
                        child: EpubSectionView(
                          key: _view,
                          file: widget.file,
                          section: _book.sections[_opened.section],
                          offset: _opened.offset,
                          fontSize: settings.fontSize * (isTelevision ? 1.3 : 1),
                          maxWidth: settings.margins.maxWidth,
                          onLink: _openLink,
                          onPosition: _onPosition,
                          footer: switch (_opened.section) {
                            _ when _note => const SizedBox(height: 200),
                            final section when section == _book.bodyEnd || section == _book.sections.length - 1 =>
                              _BookEnd(
                                next: _nextBook,
                                focusNode: _endButton,
                                onNext: _openNext,
                                onNextSection: section < _book.sections.length - 1 ? _next : null,
                              ),
                            final section => _SectionEnd(onNext: _next, onPrevious: section > 0 ? _previous : null),
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            IgnorePointer(
              ignoring: !visible,
              child: ExcludeFocus(
                excluding: !visible,
                child: ExcludeSemantics(
                  excluding: !visible,
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onFocusChange: (value) => setState(() => _controlsFocused = value),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: visible ? 1 : 0,
                      child: EpubReaderControls(
                        title: widget.book.seriesUnitTitle(context.localized),
                        book: _book,
                        status: _status,
                        firstFocus: _firstControl,
                        onPrevious: _previous,
                        onNext: _next,
                        onOpen: (location) {
                          _history.clear();
                          _showControls(false);
                          _go(location);
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_history.isNotEmpty)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom + 80),
                  child: FilledButton.icon(
                    focusNode: _returnButton,
                    onPressed: _return,
                    icon: const Icon(Icons.undo_rounded),
                    label: Text(context.localized.bookEpubReturn),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Another width moves every line: open again at the same paragraph.
  void _keepPlaceAt(double width) {
    final previous = _width;
    _width = width;
    if (previous != null && previous != width) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _reopen();
        }
      });
    }
  }
}

class _SectionEnd extends StatelessWidget {
  final VoidCallback onNext;
  final VoidCallback? onPrevious;
  const _SectionEnd({required this.onNext, required this.onPrevious});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 48, bottom: 120),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        runSpacing: 12,
        children: [
          if (onPrevious != null)
            TextButton(onPressed: onPrevious, child: Text(context.localized.bookEpubPreviousSection)),
          FilledButton.tonal(onPressed: onNext, child: Text(context.localized.bookEpubNextSection)),
        ],
      ),
    );
  }
}

class _BookEnd extends StatelessWidget {
  final BookModel? next;
  final FocusNode focusNode;
  final ValueChanged<BookModel> onNext;

  /// Notes or licence after the text.
  final VoidCallback? onNextSection;
  const _BookEnd({required this.next, required this.focusNode, required this.onNext, required this.onNextSection});

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final next = this.next;
    return Padding(
      padding: const EdgeInsets.only(top: 64, bottom: 120),
      child: Column(
        children: [
          Text(l10n.bookEpubFinished, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          if (next != null) ...[
            FilledButton(
              focusNode: focusNode,
              onPressed: () => onNext(next),
              child: Text(l10n.bookEpubNextBook(next.seriesUnitTitle(context.localized)), textAlign: TextAlign.center),
            ),
            const SizedBox(height: 12),
          ],
          FilledButton.tonal(
            focusNode: next == null ? focusNode : null,
            onPressed: () => Navigator.of(context).maybePop(),
            child: Text(l10n.close),
          ),
          if (onNextSection != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onNextSection, child: Text(l10n.bookEpubNextSection)),
          ],
        ],
      ),
    );
  }
}
