import 'package:collection/collection.dart';

enum EpubProblem {
  /// Not an EPUB, damaged, or without any readable page.
  broken,

  /// DRM.
  protected,

  /// The server doesn't let this user download files.
  forbidden,

  /// Neither a connection nor the file on the device.
  offline,
}

class EpubException implements Exception {
  final EpubProblem problem;
  const EpubException(this.problem);

  @override
  String toString() => 'EpubException(${problem.name})';
}

/// A place in the text, independent of the screen: [offset] counts characters from the start of the section.
class EpubLocation {
  final int section;
  final int offset;
  const EpubLocation(this.section, this.offset);

  bool operator <=(EpubLocation other) =>
      section < other.section || (section == other.section && offset <= other.offset);

  @override
  bool operator ==(Object other) => other is EpubLocation && other.section == section && other.offset == offset;

  @override
  int get hashCode => Object.hash(section, offset);

  @override
  String toString() => '$section:$offset';
}

/// A paragraph or a small group of them: clean HTML that is laid out in one go.
class EpubBlock {
  final String html;

  /// Characters of text, at least 1 so that images have a place.
  final int length;

  /// Space above, in font heights.
  final double gap;
  const EpubBlock(this.html, this.length, this.gap);
}

/// A page of the spine, or one chapter of a page that holds a whole book.
class EpubSection {
  final String path;
  final List<EpubBlock> blocks;

  /// Offsets of the ids of the page.
  final Map<String, int> anchors;
  final List<int> _starts;
  final int length;

  /// Notes, licence, credits: not the text itself.
  final bool isBackMatter;

  EpubSection._(this.path, this.blocks, this.anchors, this._starts, this.length, this.isBackMatter);

  factory EpubSection(
    String path,
    List<EpubBlock> blocks, {
    Map<String, int> anchors = const {},
    bool isBackMatter = false,
  }) {
    final starts = <int>[];
    var length = 0;
    for (final block in blocks) {
      starts.add(length);
      length += block.length;
    }
    return EpubSection._(path, blocks, anchors, starts, length, isBackMatter);
  }

  int startOf(int block) => block < _starts.length ? _starts[block] : length;

  /// Index of the block holding [offset].
  int blockAt(int offset) {
    var low = 0;
    var high = _starts.length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (_starts[middle] <= offset) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }
}

class EpubTocEntry {
  final String title;
  final int depth;
  final EpubLocation target;
  const EpubTocEntry(this.title, this.depth, this.target);
}

class EpubBook {
  final String title;

  /// Never empty, and no section is.
  final List<EpubSection> sections;
  final List<EpubTocEntry> toc;
  final Map<String, EpubLocation> _files;
  final List<int> _starts;
  final int _length;

  EpubBook._(this.title, this.sections, this.toc, this._files, this._starts, this._length);

  /// [files] gives the first location of each page, empty ones included.
  factory EpubBook({
    required String title,
    required List<EpubSection> sections,
    required List<EpubTocEntry> toc,
    required Map<String, EpubLocation> files,
  }) {
    final starts = <int>[];
    var length = 0;
    for (final section in sections) {
      starts.add(length);
      length += section.length;
    }
    return EpubBook._(title, sections, toc, files, starts, length);
  }

  /// Last section of the text: whoever finishes it has read the book, whatever notes or licence follow.
  late final int bodyEnd = switch (sections.lastIndexWhere((e) => !e.isBackMatter)) {
    -1 => sections.length - 1,
    final index => index,
  };

  EpubLocation get end => EpubLocation(sections.length - 1, sections.last.length);

  /// 0 to 1 over the whole book, sections weighted by their text.
  double fractionOf(EpubLocation location) => ((_starts[location.section] + location.offset) / _length).clamp(0.0, 1.0);

  EpubLocation locationAt(double fraction) {
    if (fraction.isNaN || fraction <= 0) {
      return const EpubLocation(0, 0);
    }
    // The server keeps hundred-thousandths, up to dozens of characters in a long book. A paragraph starting within that
    // margin is the one that was saved; otherwise the exact place doesn't matter.
    final exact = fraction * _length;
    final margin = 0.0000051 * _length;
    // A chapter left at its very top comes first: the last line of the one before can be within the margin too.
    final top = minBy(_starts, (start) => (start - exact).abs())!;
    if ((top - exact).abs() <= margin) {
      return _locationAtOffset(top);
    }
    final earliest = _locationAtOffset((exact - margin).ceil());
    final section = sections[earliest.section];
    final block = section.blockAt(earliest.offset);
    final start = section.startOf(block) == earliest.offset ? earliest.offset : section.startOf(block + 1);
    if (_starts[earliest.section] + start <= exact + margin) {
      return _locationAtOffset(_starts[earliest.section] + start);
    }
    return _locationAtOffset(exact.floor());
  }

  EpubLocation _locationAtOffset(int offset) {
    final position = offset.clamp(0, _length - 1);
    var section = _starts.length - 1;
    while (_starts[section] > position) {
      section--;
    }
    return EpubLocation(section, position - _starts[section]);
  }

  /// Target of a link; the top of the page when it has no such anchor, null when the page isn't part of the book.
  EpubLocation? resolve(String path, String? anchor) {
    final top = _files[path];
    if (top == null || anchor == null || anchor.isEmpty) {
      return top;
    }
    for (var i = top.section; i < sections.length && sections[i].path == path; i++) {
      final offset = sections[i].anchors[anchor];
      if (offset != null) {
        return EpubLocation(i, offset);
      }
    }
    return top;
  }

  /// Entry of the table of contents being read at [location], or -1.
  int tocIndexAt(EpubLocation location) {
    var found = -1;
    for (var i = 0; i < toc.length; i++) {
      if (toc[i].target <= location && (found < 0 || toc[found].target <= toc[i].target)) {
        found = i;
      }
    }
    return found;
  }
}
