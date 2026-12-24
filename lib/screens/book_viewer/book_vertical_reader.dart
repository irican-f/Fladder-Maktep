import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/screens/book_viewer/book_viewer_edge_page.dart';

/// Webtoon mode: the pages as one strip without gaps, then [endPage].
///
/// Every height is known from the page sizes, so only the pieces around the screen are built, and zooming or turning
/// the device keeps the same place.
class BookVerticalReader extends StatefulWidget {
  const BookVerticalReader({
    required this.pages,
    required this.initialPage,
    required this.viewController,
    required this.onPageChanged,
    required this.onZoomChanged,
    required this.onEndVisible,
    required this.endPage,
    this.initialFraction = 0,
    this.initialZoom = 1,
    this.onScrolled,
    this.onShown,
    super.key,
  });

  final List<BookPage> pages;

  /// Counted from 1; 0 is the start, `pages.length + 1` the end.
  final int initialPage;

  /// How far down [initialPage] to open.
  final double initialFraction;

  /// Strip width against [comfortableWidth]. A strip wider than the screen moves sideways.
  final double initialZoom;
  final BookViewController viewController;

  /// Called with the page at the top of the screen, or `pages.length + 1` once the last one was seen to its end.
  final ValueChanged<int> onPageChanged;

  /// Called at every move with the place at the top of the screen; may come during a layout.
  final ValueChanged<BookSpot>? onScrolled;

  /// Called with the first and the last page on screen, counted from 1, moved or not; may come during a layout.
  final void Function(int first, int last)? onShown;
  final ValueChanged<double> onZoomChanged;

  /// Whether [endPage] fills most of the screen.
  final ValueChanged<bool> onEndVisible;
  final Widget endPage;

  static const minZoom = 0.3;

  /// Against the screen width.
  static const maxWidth = 5.0;

  /// The whole width of a phone; on a wide screen, narrow enough for a panel to fit in the height.
  static double comfortableWidth(Size view) => math.min(view.width, view.height * 0.72);

  @override
  State<BookVerticalReader> createState() => _BookVerticalReaderState();
}

class _BookVerticalReaderState extends State<BookVerticalReader> {
  late StripLayout _layout = StripLayout(widget.pages);

  /// The place asked for, until the user moves: a page whose size was only a guess is still opened there.
  BookSpot? _place;

  /// Not since the opening: what comes on screen by itself was not read.
  bool _hasMoved = false;
  late final Listenable _arrivals = Listenable.merge(widget.pages.map((page) => page.changes));
  bool _isArriving = false;
  ScrollController? _scroll;
  late int _page = widget.initialPage;
  bool _endVisible = false;

  late double _zoom = math.max(widget.initialZoom, BookVerticalReader.minZoom);

  /// Zoom the PDF pages are drawn for: follows [_zoom] once the gesture ends.
  late double _sharpZoom = _zoom;
  double _gestureZoom = 1;

  /// Left edge of a strip wider than the screen.
  double _left = 0;

  Size _view = Size.zero;
  double _pixelRatio = 1;

  /// Where an animated key scroll is going, so that holding the key adds up.
  double? _target;

  double get _baseWidth => BookVerticalReader.comfortableWidth(_view);
  double get _width => math.min(_baseWidth * _zoom, _view.width * BookVerticalReader.maxWidth);
  double get _maxOffset => math.max(0, _layout.height * _width);

  @override
  void initState() {
    super.initState();
    _place = (page: widget.initialPage, fraction: widget.initialFraction);
    _arrivals.addListener(_onArrival);
    widget.viewController.attach(
      this,
      jumpToPage: _jumpToPage,
      turn: (direction) => _scrollBy(direction * _view.height * 0.9),
      scroll: (direction) => _scrollBy(direction * _view.height * 0.3),
      zoom: (factor) {
        _setZoom(_zoom * factor, _view.center(Offset.zero));
        _settleZoom();
      },
      drag: _drag,
      fling: _fling,
      retry: _retry,
    );
  }

  void _leavePlace() {
    _place = null;
    _hasMoved = true;
  }

  Iterable<int> get _shown sync* {
    final offset = _scroll?.offset ?? 0;
    for (var page = _layout.pageAt(offset, _width); page <= widget.pages.length; page++) {
      if (_layout.offsetOf(page, _width) >= offset + _view.height) {
        return;
      }
      yield page;
    }
  }

  bool _retry() {
    final failed = _shown
        .map((page) => widget.pages[page - 1])
        .where((page) => page.arrival == PageArrival.failed)
        .firstOrNull;
    failed?.retry();
    return failed != null;
  }

  @override
  void dispose() {
    _arrivals.removeListener(_onArrival);
    widget.viewController.detach(this);
    _scroll?.dispose();
    super.dispose();
  }

  void _onArrival() => setState(() => _isArriving = true);

  /// Pages came, maybe with another size than their guess: nothing the user looks at moves. During the layout: earlier,
  /// the next step of a fling would undo it.
  void _layOutAgain() {
    _isArriving = false;
    final next = StripLayout(widget.pages);
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients || _width == 0) {
      _layout = next;
      return;
    }
    final offset = scroll.offset;
    final wanted = switch (_place) {
      final place? => _offsetOf(place, next),
      null => _layout.offsetAfter(next, offset, _width, _view.height, _pixelRatio),
    };
    _layout = next;
    if (wanted != offset) {
      // A fling goes on from there at the same speed.
      scroll.position.correctBy(wanted.clamp(0.0, _maxOffset).toDouble() - offset);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_target case final target? when wanted != offset) {
        _animateTo((target + wanted - offset).clamp(0.0, _maxOffset).toDouble());
      }
      _prepareNext();
      _track();
    });
  }

  double _offsetOf(BookSpot place, StripLayout layout) {
    if (place.page > widget.pages.length) {
      return layout.height * _width;
    }
    return layout.offsetOf(place.page, _width) + place.fraction * layout.aspectOf(math.max(1, place.page)) * _width;
  }

  void _jumpToPage(int page) {
    _target = null;
    _place = (page: math.max(1, page), fraction: 0);
    _hasMoved = true;
    _jumpTo(page > widget.pages.length ? _maxOffset : _layout.offsetOf(page, _width));
    // The slider moved the page number already: the end can be on screen before the last page reaches the top.
    widget.onPageChanged(_page);
  }

  /// A finger that slides over the bars instead of the strip. Null when it comes down.
  void _drag(double? delta) {
    _target = null;
    if (delta != null) {
      _leavePlace();
    }
    _jumpTo((_scroll?.offset ?? 0) - (delta ?? 0));
    if (delta == null) {
      // It may have landed on the slider, which then showed another page.
      widget.onPageChanged(_page);
    }
  }

  void _fling(double velocity) {
    if (velocity != 0) {
      _leavePlace();
    }
    if (_scroll?.position case final ScrollPositionWithSingleContext position) {
      position.goBallistic(-velocity);
    }
  }

  void _jumpTo(double offset) => _scroll?.jumpTo(offset.clamp(0, _maxOffset).toDouble());

  void _scrollBy(double distance) {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients) {
      return;
    }
    final target = ((_target ?? scroll.offset) + distance).clamp(0.0, _maxOffset).toDouble();
    _leavePlace();
    _animateTo(target);
  }

  void _animateTo(double target) {
    _target = target;
    _scroll!.animateTo(target, duration: const Duration(milliseconds: 160), curve: Curves.easeOut).whenComplete(() {
      if (_target == target) {
        _target = null;
      }
    });
  }

  void _setZoom(double value, Offset focus) {
    final scroll = _scroll;
    if (_view.isEmpty) {
      return;
    }
    final widest = _view.width * BookVerticalReader.maxWidth / _baseWidth;
    final zoom = value.clamp(BookVerticalReader.minZoom, widest).toDouble();
    if (zoom == _zoom || scroll == null || !scroll.hasClients) {
      return;
    }
    final ratio = zoom / _zoom;
    _leavePlace();
    setState(() {
      _zoom = zoom;
      // The point under the fingers stays there. The offset changes together with the heights, in the same layout.
      _left = _clampLeft(focus.dx - (focus.dx - _left) * ratio);
      scroll.position.correctPixels(((scroll.offset + focus.dy) * ratio - focus.dy).clamp(0, _maxOffset).toDouble());
    });
    _track();
  }

  double _clampLeft(double left) => left.clamp(math.min(0.0, _view.width - _width), 0.0).toDouble();

  void _settleZoom() {
    if (_sharpZoom != _zoom) {
      setState(() => _sharpZoom = _zoom);
      // Kept for the next books, but never wider than the screen.
      widget.onZoomChanged(math.min(_zoom, _view.width / _baseWidth));
    }
  }

  void _track() {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients || _width == 0) {
      return;
    }
    final offset = scroll.offset;
    var page = _layout.pageAt(offset, _width);
    widget.onShown?.call(page, _shown.lastOrNull ?? page);
    if (!_hasMoved) {
      return;
    }
    final pageHeight = _layout.aspectOf(page) * _width;
    widget.onScrolled?.call((
      page: page,
      fraction: ((offset - _layout.offsetOf(page, _width)) / pageHeight).clamp(0.0, 1.0).toDouble(),
    ));
    // Where the book ends is only known with its last page.
    final hasEnd = widget.pages.last.arrival == PageArrival.there;
    if (hasEnd && offset + _view.height >= _layout.height * _width && offset > 0) {
      page = widget.pages.length + 1;
    } else if (offset <= 0) {
      // Not started, unless page 1 was already the saved one.
      page = math.min(_page, 1);
    }
    final endVisible = hasEnd && offset + _view.height / 2 >= _layout.height * _width;
    if (page == _page && endVisible == _endVisible) {
      return;
    }
    if (page != _page) {
      _page = page;
      _prepareNext();
    }
    // A resize moves the offset during layout, when nothing may rebuild.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (endVisible != _endVisible) {
          setState(() => _endVisible = endVisible);
        }
        widget.onPageChanged(_page);
        widget.onEndVisible(_endVisible);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _prepareNext() {
    if (_page < widget.pages.length) {
      widget.pages[_page].prepare();
    }
  }

  void _measure(Size view, double pixelRatio) {
    _pixelRatio = pixelRatio;
    if (view == _view || view.isEmpty) {
      return;
    }
    final oldWidth = _width;
    _view = view;
    final scroll = _scroll;
    if (scroll == null) {
      final offset = _offsetOf(_place!, _layout);
      _scroll = ScrollController(initialScrollOffset: offset)..addListener(_track);
      _left = _clampLeft((view.width - _width) / 2);
      _prepareNext();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _track();
        }
      });
    } else if (scroll.hasClients && oldWidth > 0) {
      _target = null;
      scroll.position.correctPixels(scroll.offset * _width / oldWidth);
      _left = _clampLeft(_left);
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (HardwareKeyboard.instance.isControlPressed) {
        _setZoom(_zoom * (event.scrollDelta.dy > 0 ? 1 / 1.1 : 1.1), event.localPosition);
        _settleZoom();
      } else {
        _target = null;
        _leavePlace();
        _jumpTo((_scroll?.offset ?? 0) + event.scrollDelta.dy);
      }
    });
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (details.scale != 1) {
      _setZoom(_gestureZoom * details.scale, details.localFocalPoint);
    }
    final left = _clampLeft(_left + details.focalPointDelta.dx);
    if (_width > _view.width && left != _left) {
      setState(() => _left = left);
    }
    if (details.focalPointDelta.dy != 0) {
      _leavePlace();
      _jumpTo((_scroll?.offset ?? 0) - details.focalPointDelta.dy);
    }
  }

  void _onScaleEnd(ScaleEndDetails details) {
    _settleZoom();
    if (details.pointerCount == 0) {
      _fling(details.velocity.pixelsPerSecond.dy);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        _measure(constraints.biggest, pixelRatio);
        if (_isArriving) {
          _layOutAgain();
        }
        if (_view.isEmpty) {
          return const SizedBox.shrink();
        }
        final spare = _view.width - _width;
        return Semantics(
          onScrollUp: () => widget.viewController.turn?.call(1),
          onScrollDown: () => widget.viewController.turn?.call(-1),
          child: Listener(
            onPointerSignal: _onPointerSignal,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.viewController.toggleControls,
              // One recognizer for scrolling, moving sideways and pinching: a list's own drag would fight the pinch.
              onScaleStart: (_) {
                _target = null;
                _gestureZoom = _zoom;
                // Stops a fling.
                _jumpTo(_scroll?.offset ?? 0);
              },
              onScaleUpdate: _onScaleUpdate,
              onScaleEnd: _onScaleEnd,
              child: CustomScrollView(
                controller: _scroll,
                physics: const NeverScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                scrollCacheExtent: const ScrollCacheExtent.viewport(1.5),
                slivers: [
                  SliverVariedExtentList.builder(
                    itemCount: _layout.tiles.length,
                    itemExtentBuilder: (index, _) =>
                        index < _layout.tiles.length ? _layout.extentOf(index, _width, _pixelRatio) : null,
                    itemBuilder: (context, index) {
                      final tile = _layout.tiles[index];
                      final page = widget.pages[tile.page];
                      final height = _layout.extentOf(index, _width, _pixelRatio);
                      return OverflowBox(
                        alignment: Alignment(spare < 0 ? _left / (spare / 2) - 1 : 0, -1),
                        minWidth: _width,
                        maxWidth: _width,
                        // One pixel under the next piece: between two offsets a dark line would show at the joint.
                        minHeight: height + 1 / _pixelRatio,
                        maxHeight: height + 1 / _pixelRatio,
                        child: _Tile(
                          page: page,
                          number: tile.page + 1,
                          tile: tile.tile,
                          image: page.damage == PageDamage.unreadable || page.arrival != PageArrival.there
                              ? null
                              : page.tileImage(
                                  tile.tile,
                                  viewWidth: _view.width * _pixelRatio,
                                  zoom: _sharpZoom * _baseWidth / _view.width,
                                ),
                        ),
                      );
                    },
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: _view.height,
                      child: ColoredBox(
                        color: Colors.black,
                        // Always built: from any page, a remote would jump to its button, and the strip with it.
                        child: ExcludeFocus(excluding: !_endVisible, child: widget.endPage),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One piece of a page.
class _Tile extends StatefulWidget {
  const _Tile({required this.page, required this.number, required this.tile, required this.image});

  final BookPage page;
  final int number;
  final int tile;

  /// Null for a page that can't be read.
  final ImageProvider? image;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  /// Zooming loads the piece again: the old one stays meanwhile.
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final image = widget.image;
    if (page.arrival != PageArrival.there) {
      // Said once for a page in several pieces.
      return page.arrival == PageArrival.failed && widget.tile == 0
          ? BookPageError(page: widget.number, onRetry: page.retry)
          : BookPageAwaited(isFailed: page.arrival == PageArrival.failed);
    }
    if (image == null) {
      return BookPageError(page: widget.number);
    }
    final picture = Image(
      image: image,
      fit: BoxFit.fill,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        _shown = _shown || frame != null || wasSynchronouslyLoaded;
        return _shown ? child : _Waiting(page: page, tile: widget.tile);
      },
      // Said once for a page in several pieces.
      errorBuilder: (context, error, stackTrace) =>
          widget.tile == 0 ? BookPageError(page: widget.number) : const SizedBox.expand(),
    );
    return widget.tile == page.tileCount - 1 && page.damage == PageDamage.incomplete
        ? Stack(fit: StackFit.expand, children: [picture, const BookPageIncomplete()])
        : picture;
  }
}

/// In place of a piece that is not ready: the same part of the page's preview, else a spinner.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.page, required this.tile});

  final BookPage page;
  final int tile;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // A piece can be taller than the screen: one spinner is always in sight.
      final spinners = Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var i = 0; i < math.max(1, constraints.maxHeight ~/ 400); i++)
            const CircularProgressIndicator(strokeCap: StrokeCap.round),
        ],
      );
      final preview = page.preview;
      if (preview == null) {
        return spinners;
      }
      final scale = constraints.maxWidth / page.width;
      return ClipRect(
        child: Stack(
          children: [
            Positioned(
              top: -tile * page.tileHeight * scale,
              left: 0,
              width: constraints.maxWidth,
              height: page.height * scale,
              child: Image(
                image: preview,
                fit: BoxFit.fill,
                frameBuilder: (context, child, frame, _) => frame == null ? const SizedBox.shrink() : child,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            Positioned.fill(child: spinners),
          ],
        ),
      );
    },
  );
}
