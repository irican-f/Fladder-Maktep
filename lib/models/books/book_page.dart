import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// What is wrong with the file of a page.
enum PageDamage {
  none,

  /// Cut: only its top, or a less sharp version, can be shown.
  incomplete,
  unreadable,
}

/// Whether the content of a page is here.
enum PageArrival { there, awaited, failed }

/// One page of an opened book. [width] and [height] are known before anything is decoded; while a page is still on the
/// server they can be a guess ([isSized]).
abstract class BookPage {
  const BookPage({required this.width, required this.height, this.damage = PageDamage.none});

  /// Pixels for an image, points for a PDF.
  final double width;
  final double height;
  final PageDamage damage;

  double get aspect => height / width;

  PageArrival get arrival => PageArrival.there;

  /// Whether [width] and [height] are the real ones.
  bool get isSized => true;

  /// Tells when [arrival] or the size changes. Null for a book that is all there.
  Listenable? get changes => null;

  /// Asks again for a page that failed.
  void retry() {}

  /// Longest side ever decoded in one piece: every GPU we target holds it.
  static const maxSide = 4096;

  /// Too tall to decode in one piece without losing its width: shown as [tileCount] pieces.
  bool get isStrip;

  /// Height of each piece in the unit of [height]; the last one can be shorter.
  double get tileHeight;

  int get tileCount => isStrip ? (height / tileHeight).ceil() : 1;

  /// The whole page, for the page by page mode. [view] is the screen in physical pixels.
  ImageProvider image(Size view);

  /// One piece, for the vertical mode. [viewWidth] is the screen width in physical pixels.
  ImageProvider tileImage(int tile, {required double viewWidth, double zoom = 1});

  /// The whole page in one small image, to show while the pieces are not ready. Null when they come fast.
  ImageProvider? get preview => null;

  /// Gets the pieces ready ahead of the scroll.
  void prepare() {}
}

/// Position of every page and piece in the vertical mode, for a strip of width 1: known up front, so resuming and
/// jumping never depend on what is decoded. When a page comes with another size than its guess, a new one is made and
/// [offsetAfter] says where to go on.
class StripLayout {
  StripLayout(List<BookPage> pages) {
    var top = 0.0;
    for (final (index, page) in pages.indexed) {
      pageTops.add(top);
      _sized.add(page.isSized);
      for (var tile = 0; tile < page.tileCount; tile++) {
        tiles.add((page: index, tile: tile, top: top + tile * page.tileHeight / page.width));
      }
      top += page.aspect;
    }
    height = top;
  }

  final List<double> pageTops = [];
  final List<bool> _sized = [];
  final List<({int page, int tile, double top})> tiles = [];
  late final double height;

  /// Of a page counted from 1, when this layout was made.
  double aspectOf(int page) => (page < pageTops.length ? pageTops[page] : height) - pageTops[page - 1];

  /// The place in [next] that shows what is at [offset] here. The first page on a screen [view] tall whose size does not
  /// change stays where it is, to the pixel; without one, the same part of the page at the top stays there.
  double offsetAfter(StripLayout next, double offset, double width, double view, double pixelRatio) {
    final first = pageAt(offset, width);
    for (var page = first; page <= pageTops.length && offsetOf(page, width) < offset + view; page++) {
      if (_sized[page - 1]) {
        double snap(StripLayout layout) =>
            (layout.pageTops[page - 1] * width * pixelRatio).roundToDouble() / pixelRatio;
        return offset + snap(next) - snap(this);
      }
    }
    final bottom = height * width;
    if (offset >= bottom) {
      return next.height * width + offset - bottom;
    }
    final fraction = (offset - offsetOf(first, width)) / (aspectOf(first) * width);
    return next.offsetOf(first, width) + fraction * next.aspectOf(first) * width;
  }

  /// Height of piece [index] on a strip [width] wide, on whole physical pixels so that pieces never drift apart.
  double extentOf(int index, double width, double pixelRatio) {
    double snap(double top) => (top * width * pixelRatio).roundToDouble() / pixelRatio;
    final bottom = index + 1 < tiles.length ? tiles[index + 1].top : height;
    return snap(bottom) - snap(tiles[index].top);
  }

  /// Scroll offset of [page], counted from 1.
  double offsetOf(int page, double width) =>
      pageTops.isEmpty ? 0 : pageTops[(page - 1).clamp(0, pageTops.length - 1)] * width;

  /// The page at the top of the screen, counted from 1. Half a pixel of tolerance absorbs rounding.
  int pageAt(double offset, double width) {
    final top = (offset + 0.5) / width;
    var low = 0;
    var high = pageTops.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (pageTops[middle] <= top) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low + 1;
  }
}

/// Webtoon guess for a series without a type, the same as JellyBot's: strips more than 3 times as tall as wide hold most
/// of the height, and there are at least 3 of them. Their number alone says little, since a webtoon also has covers,
/// title cards and cut panels, and a manga can have a few fold-outs.
bool looksVertical(List<BookPage> pages) {
  final strips = pages.where((page) => page.aspect > 3);
  double height(Iterable<BookPage> pages) => pages.fold(0, (sum, page) => sum + page.aspect);
  return strips.length >= 3 && height(strips) * 2 > height(pages);
}

const _imageExtensions = {'jpg', 'jpeg', 'png', 'gif', 'bmp', 'tiff', 'tif', 'webp'};

/// An image to read, and not a hidden file or macOS metadata.
bool isPageFile(String name) {
  // Tar archives often name their files "./001.jpg".
  final parts = name.split(RegExp(r'[/\\]')).where((part) => part != '.' && part != '..').toList();
  return !parts.any((part) => part.startsWith('.') || part == '__MACOSX') &&
      parts.last.contains('.') &&
      _imageExtensions.contains(parts.last.split('.').last.toLowerCase());
}

final _digitsOrText = RegExp(r'\d+|\D+');

/// Natural order: folder by folder, page 2 before page 10.
int comparePageNames(String a, String b) {
  final foldersA = a.toLowerCase().split(RegExp(r'[/\\]'));
  final foldersB = b.toLowerCase().split(RegExp(r'[/\\]'));
  for (var level = 0; level < foldersA.length && level < foldersB.length; level++) {
    final partsA = _digitsOrText.allMatches(foldersA[level]).map((m) => m[0]!).toList();
    final partsB = _digitsOrText.allMatches(foldersB[level]).map((m) => m[0]!).toList();
    for (var i = 0; i < partsA.length && i < partsB.length; i++) {
      final numberA = BigInt.tryParse(partsA[i]);
      final numberB = BigInt.tryParse(partsB[i]);
      final order = numberA != null && numberB != null ? numberA.compareTo(numberB) : partsA[i].compareTo(partsB[i]);
      if (order != 0) {
        return order;
      }
    }
    if (partsA.length != partsB.length) {
      return partsA.length.compareTo(partsB.length);
    }
  }
  return foldersA.length != foldersB.length ? foldersA.length.compareTo(foldersB.length) : a.compareTo(b);
}
