import 'package:material_ui/material_ui.dart';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';

import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/providers/epub_reader_provider.dart';

/// Images come from the book, never from the network, the disk or the app.
class _EpubWidgetFactory extends WidgetFactory {
  final EpubFile file;
  final Color linkColor;

  /// Behind drawings without a background, made to be seen on paper; null when the page is already light.
  final Color? paper;
  _EpubWidgetFactory(this.file, this.linkColor, this.paper);

  @override
  Widget? buildImageWidget(BuildTree tree, ImageSource src) {
    Widget onPaper(Widget image) => paper == null ? image : ColoredBox(color: paper!, child: image);
    if (src.url.startsWith('data:image/svg+xml')) {
      final bytes = bytesFromDataUri(src.url);
      final text = src.image?.alt ?? '';
      if (bytes == null) {
        return null;
      }
      return onPaper(
        SvgPicture.memory(
          bytes,
          semanticsLabel: text.isEmpty ? null : text,
          placeholderBuilder: (_) => const SizedBox.shrink(),
          // Not every drawing can be shown: give its words at least, rather than wait forever.
          errorBuilder: (_, _, _) => Text(text, overflow: TextOverflow.fade),
        ),
      );
    }
    final image = super.buildImageWidget(tree, src);
    return image != null && file.mayBeTransparent(src.url) ? onPaper(image) : image;
  }

  @override
  void parse(BuildTree tree) {
    super.parse(tree);
    if (tree.element.localName == 'a' && tree.element.attributes.containsKey('href')) {
      // The package reads another theme than the app's.
      tree.inherit<Color>((resolving, color) => resolving.copyWith(style: TextStyle(color: color)), linkColor);
    }
  }

  @override
  ImageProvider? imageProviderFromNetwork(String url) => file.image(url);

  @override
  ImageProvider? imageProviderFromFileUri(String url) => null;

  @override
  ImageProvider? imageProviderFromAsset(String url) => null;

  /// Drawings are written into the page when the book is read.
  @override
  BytesLoader? imageSvgFromNetwork(String url) => null;

  @override
  BytesLoader? imageSvgFromFileUri(String url) => null;

  @override
  BytesLoader? imageSvgFromAsset(String url) => null;
}

/// One section, as a vertical scroll that only lays out what is near the screen.
///
/// It opens at [offset] and keeps no other memory: give it a new key to jump.
class EpubSectionView extends StatefulWidget {
  final EpubFile file;
  final EpubSection section;

  /// Characters from the start of the section; its length for the end.
  final int offset;
  final double fontSize;
  final double maxWidth;

  /// Shown under the text.
  final Widget footer;
  final ValueChanged<String> onLink;

  /// Called after opening ([moved] is false) and after each scroll. [atEnd] when all the text went by.
  final void Function(int offset, {required bool atEnd, required bool moved}) onPosition;

  const EpubSectionView({
    required this.file,
    required this.section,
    required this.offset,
    required this.fontSize,
    required this.maxWidth,
    required this.footer,
    required this.onLink,
    required this.onPosition,
    super.key,
  });

  @override
  State<EpubSectionView> createState() => EpubSectionViewState();
}

class EpubSectionViewState extends State<EpubSectionView> {
  static const _topSpace = 88.0;

  final _scroll = ScrollController();
  final _center = GlobalKey();

  /// The blocks laid out at the moment, by index; the footer comes after the last block.
  final _mounted = <int, BuildContext>{};
  late final List<EpubBlock> _blocks = widget.section.blocks;
  late final int _first = widget.offset >= widget.section.length
      ? _blocks.length
      : widget.section.blockAt(widget.offset);

  bool _ready = false;
  bool _reportScheduled = false;
  double? _target;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_ready) {
        _scheduleReport(moved: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _placeInsideBlock());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The list starts at the right block; go on to the right line of it.
  void _placeInsideBlock() {
    if (!mounted) {
      return;
    }
    final position = _scroll.position;
    if (widget.offset <= 0) {
      _scroll.jumpTo(position.minScrollExtent);
    } else if (_first < _blocks.length) {
      final height = _mounted[_first]?.size?.height ?? 0;
      final ratio = (widget.offset - widget.section.startOf(_first)) / _blocks[_first].length;
      _scroll.jumpTo((height * ratio).clamp(position.minScrollExtent, position.maxScrollExtent));
    }
    _ready = true;
    _scheduleReport(moved: false);
  }

  void _scheduleReport({required bool moved}) {
    if (_reportScheduled) {
      return;
    }
    _reportScheduled = true;
    // After the layout, when the blocks are where the user sees them.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reportScheduled = false;
      if (mounted) {
        _report(moved: moved);
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _report({required bool moved}) {
    final viewport = context.findRenderObject() as RenderBox;
    var top = -1;
    var ratio = 0.0;
    var topPosition = double.negativeInfinity;
    var atEnd = false;
    for (final MapEntry(key: index, value: context) in _mounted.entries) {
      final box = context.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) {
        continue;
      }
      final position = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      if (index == _blocks.length) {
        atEnd = position <= viewport.size.height + 1;
      }
      if (position <= 1 && position > topPosition) {
        top = index;
        topPosition = position;
        ratio = box.size.height <= 0 ? 0 : (-position / box.size.height).clamp(0.0, 1.0);
      }
    }
    final offset = switch (top) {
      // Above the first block.
      -1 => 0,
      _ when top >= _blocks.length => widget.section.length,
      _ => widget.section.startOf(top) + (ratio * (_blocks[top].length - 1)).floor(),
    };
    widget.onPosition(offset, atEnd: atEnd, moved: moved);
  }

  /// Height of the visible part.
  double get pageHeight => _scroll.position.viewportDimension;

  /// Scrolls with the keyboard or a remote. False when there is nothing more in that direction.
  bool scrollBy(double delta) {
    final position = _scroll.position;
    if (delta > 0 ? position.pixels >= position.maxScrollExtent - 1 : position.pixels <= position.minScrollExtent + 1) {
      return false;
    }
    // Held keys add up instead of restarting from where the animation is.
    final target = ((_target ?? position.pixels) + delta).clamp(position.minScrollExtent, position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
      return true;
    }
    _target = target;
    _scroll.animateTo(target, duration: const Duration(milliseconds: 150), curve: Curves.easeOut).whenComplete(() {
      if (_target == target) {
        _target = null;
      }
    });
    return true;
  }

  Widget _item(int index) {
    final isFooter = index >= _blocks.length;
    return _Tracked(
      key: ValueKey(index),
      index: index,
      mounted: _mounted,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.maxWidth),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, isFooter ? 0 : _blocks[index].gap * widget.fontSize, 20, 0),
            child: isFooter
                ? SizedBox(width: double.infinity, child: widget.footer)
                // Loose constraints: a small picture keeps its size.
                : Align(
                    alignment: AlignmentDirectional.topStart,
                    heightFactor: 1,
                    child: _BlockText(
                      file: widget.file,
                      html: _blocks[index].html,
                      fontSize: widget.fontSize,
                      onLink: widget.onLink,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The list grows both ways from the block it opens at, so that nothing before it has to be laid out.
    return Scrollbar(
      controller: _scroll,
      child: CustomScrollView(
        controller: _scroll,
        center: _center,
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: _topSpace)),
          SliverList.builder(itemCount: _first, itemBuilder: (context, index) => _item(_first - 1 - index)),
          SliverList.builder(
            key: _center,
            itemCount: _blocks.length + 1 - _first,
            itemBuilder: (context, index) => _item(_first + index),
          ),
        ],
      ),
    );
  }
}

class _BlockText extends StatelessWidget {
  final EpubFile file;
  final String html;
  final double fontSize;
  final ValueChanged<String> onLink;
  const _BlockText({required this.file, required this.html, required this.fontSize, required this.onLink});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return HtmlWidget(
      html,
      // The factory is only read once.
      key: ValueKey((colors.primary, colors.brightness)),
      buildAsync: false,
      factoryBuilder: () => _EpubWidgetFactory(
        file,
        colors.primary,
        colors.brightness == Brightness.dark ? const Color(0xFFE6E6E6) : null,
      ),
      textStyle: TextStyle(
        fontSize: fontSize,
        height: 1.55,
        fontWeight: FontWeight.w400,
        // The app's text styles pin the weight of their font, which would also hide bold words.
        fontVariations: const [],
        color: colors.onSurface,
      ),
      customStylesBuilder: (element) {
        final isPicture = element.text.trim().isEmpty && element.getElementsByTagName('img').isNotEmpty;
        return {if (element.localName == 'p') 'margin': '0 0 0.8em 0', if (isPicture) 'text-align': 'center'};
      },
      onTapUrl: (url) {
        onLink(url);
        // Always handled here: nothing opens by itself.
        return true;
      },
    );
  }
}

/// Keeps [mounted] up to date with the items that exist.
class _Tracked extends StatefulWidget {
  final int index;
  final Map<int, BuildContext> mounted;
  final Widget child;
  const _Tracked({required this.index, required this.mounted, required this.child, super.key});

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  @override
  void initState() {
    super.initState();
    widget.mounted[widget.index] = context;
  }

  @override
  void dispose() {
    widget.mounted.remove(widget.index);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
