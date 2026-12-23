import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:collection/collection.dart';

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/book_source.dart';

/// A page ready to show: what is left of a cut image, closed properly. No decoder takes a cut file as it is.
typedef CheckedPage = ({Uint8List bytes, PixelSize size, PageDamage damage});

/// Checks the bytes of a page, without decoding a healthy one.
CheckedPage checkPage(Uint8List bytes) {
  CheckedPage unreadable() => (bytes: bytes, size: unknownPageSize, damage: PageDamage.unreadable);
  final size = readImageSize(bytes);
  try {
    if (_isJpeg(bytes)) {
      if (size == null) {
        return unreadable();
      }
      final jpeg = _Jpeg(bytes);
      if (jpeg.isComplete) {
        return (bytes: bytes, size: size, damage: PageDamage.none);
      }
      final (kept, height, isWhole) = jpeg.repair() ?? (null, 0, false);
      return kept == null || height < _leastHeight(size.width)
          ? unreadable()
          : (
              bytes: kept,
              size: (width: size.width, height: height),
              damage: isWhole ? PageDamage.none : PageDamage.incomplete,
            );
    }
    if (_isPng(bytes)) {
      final chunks = _pngChunks(bytes);
      if (chunks.lastOrNull?.type == 'IEND' && size != null) {
        return (bytes: bytes, size: size, damage: PageDamage.none);
      }
      final repaired = _repairPng(bytes, chunks);
      final repairedSize = repaired == null ? null : readImageSize(repaired);
      return repairedSize == null || repairedSize.height < _leastHeight(repairedSize.width)
          ? unreadable()
          : (bytes: repaired!, size: repairedSize, damage: PageDamage.incomplete);
    }
  } catch (_) {
    // Bytes that only look like an image.
    return unreadable();
  }
  final isCutWebP =
      bytes.length > 12 &&
      String.fromCharCodes(bytes, 0, 4) == 'RIFF' &&
      ByteData.sublistView(bytes).getUint32(4, Endian.little) + 8 > bytes.length;
  return size == null || isCutWebP ? unreadable() : (bytes: bytes, size: size, damage: PageDamage.none);
}

/// Less than this tells nothing.
int _leastHeight(int width) => width ~/ 10;

bool _isJpeg(Uint8List bytes) => bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;

/// The structure of a JPEG, up to its image data.
class _Jpeg {
  _Jpeg(this.bytes) {
    var at = 2;
    while (at + 4 <= bytes.length) {
      if (bytes[at] != 0xFF) {
        throw const FormatException('JPEG marker expected');
      }
      final marker = bytes[at + 1];
      if (marker == 0xFF) {
        at++;
        continue;
      }
      final length = _uint16(at + 2);
      final data = at + 4;
      final end = at + 2 + length;
      if (end > bytes.length) {
        return;
      }
      if (marker == 0xC4) {
        _readTables(data, end);
      } else if (marker == 0xDD) {
        _restartInterval = _uint16(data);
      } else if (marker >= 0xC0 && marker <= 0xC2) {
        _isProgressive = marker == 0xC2;
        _heightAt = data + 1;
        for (var i = 0; i < bytes[data + 5]; i++) {
          final sampling = bytes[data + 7 + i * 3];
          _components[bytes[data + 6 + i * 3]] = (across: sampling >> 4, down: sampling & 15);
        }
      } else if (marker == 0xDA) {
        for (var i = 0; i < bytes[data]; i++) {
          final tables = bytes[data + 2 + i * 2];
          _scan.add((component: bytes[data + 1 + i * 2], dc: tables >> 4, ac: 16 + (tables & 15)));
        }
        _imageAt = end;
        return;
      }
      at = end;
    }
  }

  final Uint8List bytes;
  final Map<int, ({int across, int down})> _components = {};
  final List<({int component, int dc, int ac})> _scan = [];

  /// Code length and value for each 16 next bits; the AC tables come after 16.
  final Map<int, Uint16List> _tables = {};
  bool _isProgressive = false;
  int _restartInterval = 0;
  int? _heightAt;
  int? _imageAt;

  int _uint16(int at) => bytes[at] << 8 | bytes[at + 1];

  void _readTables(int from, int end) {
    var at = from;
    while (at < end) {
      final id = bytes[at++];
      final table = Uint16List(65536);
      var symbolAt = at + 16;
      var code = 0;
      for (var length = 1; length <= 16; length++) {
        for (var i = 0; i < bytes[at + length - 1]; i++) {
          final first = code << (16 - length);
          table.fillRange(first, first + (1 << (16 - length)), length << 8 | bytes[symbolAt++]);
          code++;
        }
        code <<= 1;
      }
      _tables[id] = table;
      at = symbolAt;
    }
  }

  /// The end marker can't appear inside the image data, so looking for it from the end is enough, junk after it or not.
  bool get isComplete {
    final imageAt = _imageAt;
    if (imageAt == null) {
      return false;
    }
    for (var at = bytes.length - 2; at >= imageAt; at--) {
      if (bytes[at] == 0xFF && bytes[at + 1] == 0xD9) {
        return true;
      }
    }
    return false;
  }

  /// The file closed after its last complete part, the height it shows, and whether the picture is all there, at worst a
  /// little less sharp. Null when nothing can be shown.
  (Uint8List, int, bool)? repair() {
    final imageAt = _imageAt;
    final heightAt = _heightAt;
    if (imageAt == null || heightAt == null) {
      return null;
    }
    final height = _uint16(heightAt);
    if (_isProgressive) {
      return _repairPasses(imageAt, height);
    }
    final (rows, end) = _completeRows(imageAt);
    final kept = rows < height ? rows : height;
    if (kept == 0) {
      return null;
    }
    final closed = _closedAt(end);
    closed[heightAt] = kept >> 8;
    closed[heightAt + 1] = kept & 255;
    return (closed, kept, false);
  }

  Uint8List _closedAt(int end) => Uint8List(end + 2)
    ..setRange(0, end, bytes)
    ..[end] = 0xFF
    ..[end + 1] = 0xD9;

  /// Progressive: each pass covers the whole image and adds detail to it. The last one is cut.
  (Uint8List, int, bool)? _repairPasses(int imageAt, int height) {
    final complete = <_Pass>[];
    _Pass? last;
    var at = 2;
    // The tables change on the way: those of the last pass are the current ones at the end.
    while (at + 4 <= bytes.length) {
      if (bytes[at] != 0xFF || bytes[at + 1] == 0 || bytes[at + 1] == 0xFF || bytes[at + 1] & 0xF8 == 0xD0) {
        at++;
        continue;
      }
      final marker = bytes[at + 1];
      final end = at + 2 + _uint16(at + 2);
      if (end > bytes.length) {
        break;
      }
      if (marker == 0xC4) {
        _readTables(at + 4, end);
      } else if (marker == 0xDD) {
        _restartInterval = _uint16(at + 4);
      } else if (marker == 0xDA) {
        if (last != null) {
          complete.add(last);
        }
        final count = bytes[at + 4];
        last = (
          at: at,
          data: end,
          components: [for (var i = 0; i < count; i++) bytes[at + 5 + i * 2]],
          table: 16 + (bytes[at + 6] & 15),
          first: bytes[end - 3],
          last: bytes[end - 2],
          isRefinement: bytes[end - 1] >> 4 > 0,
        );
      }
      at = end;
    }
    if (last == null || complete.isEmpty) {
      return null;
    }
    bool has(int component, bool Function(_Pass pass) detail) =>
        complete.any((pass) => pass.components.contains(component) && detail(pass));
    // The colours, and the shapes of the brightness: what is left to come is fine detail.
    final isWhole =
        _components.keys.every((component) => has(component, (pass) => pass.first == 0)) &&
        has(_components.keys.first, (pass) => pass.first == 1);
    return (_completedPass(last, height) ?? _closedAt(last.at), height, isWhole);
  }

  /// The cut pass kept as far as it goes, then ended by the book for each block that is missing: not every decoder
  /// accepts a pass that stops. Null for the kinds of passes that bring little.
  Uint8List? _completedPass(_Pass pass, int height) {
    final table = _tables[pass.table];
    if (pass.first == 0 || pass.isRefinement || pass.components.length != 1 || _restartInterval > 0 || table == null) {
      return null;
    }
    final endOfBlock = Iterable<int>.generate(
      65536,
    ).firstWhereOrNull((code) => table[code] != 0 && table[code] & 255 == 0);
    final sampling = _components[pass.components.single];
    if (endOfBlock == null || sampling == null) {
      return null;
    }
    int blocks(int pixels, int own, int most) => ((pixels * own + most - 1) ~/ most + 7) ~/ 8;
    final across = blocks(_uint16(_heightAt! + 2), sampling.across, _components.values.map((e) => e.across).max);
    final down = blocks(height, sampling.down, _components.values.map((e) => e.down).max);
    final total = across * down;

    final bits = _Bits(bytes, pass.data);
    var done = 0;
    var kept = 0;
    while (done < total) {
      var ended = 1;
      for (var i = pass.first; i <= pass.last; i++) {
        final value = bits.code(table);
        final run = value >> 4;
        if (value & 15 > 0) {
          i += run;
          bits.skip(value & 15);
        } else if (run == 15) {
          i += 15;
        } else {
          // This block and the following ones have nothing more.
          ended = (1 << run) + bits.read(run);
          break;
        }
      }
      if (bits.isOver || done + ended > total) {
        break;
      }
      done += ended;
      kept = bits.taken;
    }

    final length = table[endOfBlock] >> 8;
    final code = endOfBlock >> (16 - length);
    final output = BytesBuilder()..add(Uint8List.sublistView(bytes, 0, pass.data));
    var pending = 0;
    var count = 0;
    void write(int value, int size) {
      pending = (pending << size | value) & 0xFFFFFFFF;
      count += size;
      while (count >= 8) {
        count -= 8;
        final byte = pending >> count & 255;
        output.addByte(byte);
        if (byte == 0xFF) {
          output.addByte(0);
        }
      }
    }

    var at = pass.data;
    for (var left = kept; left > 0; left -= 8) {
      final byte = bytes[at];
      at += byte == 0xFF ? 2 : 1;
      left >= 8 ? write(byte, 8) : write(byte >> (8 - left), left);
    }
    for (var block = done; block < total; block++) {
      write(code, length);
    }
    if (count > 0) {
      write((1 << (8 - count)) - 1, 8 - count);
    }
    output.add(const [0xFF, 0xD9]);
    return output.takeBytes();
  }

  /// Pixel rows whose data is all there, and where it ends: reads the codes without computing the image.
  (int, int) _completeRows(int imageAt) {
    if (_scan.length != _components.length) {
      return (0, imageAt);
    }
    final isSingle = _scan.length == 1;
    var widest = 1;
    var tallest = 1;
    if (!isSingle) {
      for (final component in _components.values) {
        widest = component.across > widest ? component.across : widest;
        tallest = component.down > tallest ? component.down : tallest;
      }
    }
    final blocks = <(Uint16List, Uint16List)>[
      for (final part in _scan)
        for (
          var i = 0;
          i < (isSingle ? 1 : _components[part.component]!.across * _components[part.component]!.down);
          i++
        )
          (_tables[part.dc]!, _tables[part.ac]!),
    ];
    final unitsAcross = (_uint16(_heightAt! + 2) + 8 * widest - 1) ~/ (8 * widest);
    final rowsNeeded = (_uint16(_heightAt!) + 8 * tallest - 1) ~/ (8 * tallest);
    final bits = _Bits(bytes, imageAt);
    var rows = 0;
    var end = imageAt;
    var units = 0;
    while (rows < rowsNeeded) {
      for (var unit = 0; unit < unitsAcross; unit++) {
        if (_restartInterval > 0 && units > 0 && units % _restartInterval == 0 && !bits.restart()) {
          return (rows * 8 * tallest, end);
        }
        for (final (dc, ac) in blocks) {
          bits.skip(bits.code(dc));
          for (var i = 1; i < 64; i++) {
            final value = bits.code(ac);
            if (value == 0) {
              break;
            }
            i += value >> 4;
            bits.skip(value & 15);
          }
        }
        if (bits.isOver) {
          return (rows * 8 * tallest, end);
        }
        units++;
      }
      rows++;
      end = bits.position;
    }
    return (rows * 8 * tallest, end);
  }
}

typedef _Pass = ({
  int at,
  int data,
  List<int> components,
  int table,

  /// Of the 64 details of a block, those this pass brings; 0 is the colour itself.
  int first,
  int last,
  bool isRefinement,
});

/// Bits of JPEG image data; zeros after the end, which [isOver] tells.
class _Bits {
  _Bits(this.bytes, this.position);

  final Uint8List bytes;
  int position;
  int _bits = 0;
  int _count = 0;
  int _missing = 0;
  bool _isInvalid = false;

  /// Read so far.
  int taken = 0;

  bool get isOver => _isInvalid || _count < _missing;

  void _fill() {
    while (_count <= 16) {
      var byte = 0;
      if (position < bytes.length && (bytes[position] != 0xFF || _isData(position))) {
        byte = bytes[position];
        position += byte == 0xFF ? 2 : 1;
      } else {
        _missing += 8;
      }
      _bits = (_bits << 8 | byte) & 0xFFFFFF;
      _count += 8;
    }
  }

  bool _isData(int at) => at + 1 < bytes.length && bytes[at + 1] == 0;

  int code(Uint16List table) {
    _fill();
    final found = table[(_bits >> (_count - 16)) & 0xFFFF];
    if (found == 0) {
      _isInvalid = true;
      return 0;
    }
    _count -= found >> 8;
    taken += found >> 8;
    return found & 255;
  }

  void skip(int count) => read(count);

  int read(int count) {
    _fill();
    _count -= count;
    taken += count;
    return _bits >> _count & ((1 << count) - 1);
  }

  /// Goes past a restart marker; false when it isn't there.
  bool restart() {
    if (isOver || position + 1 >= bytes.length || bytes[position] != 0xFF || bytes[position + 1] & 0xF8 != 0xD0) {
      return false;
    }
    position += 2;
    _bits = _count = _missing = 0;
    return true;
  }
}

bool _isPng(Uint8List bytes) =>
    bytes.length > 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47;

typedef _Chunk = ({String type, int from, int to});

/// Chunks up to the end of the file; the last one can be cut.
List<_Chunk> _pngChunks(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final chunks = <_Chunk>[];
  var at = 8;
  while (at + 8 <= bytes.length) {
    final from = at + 8;
    final to = from + data.getUint32(at);
    chunks.add((
      type: String.fromCharCodes(bytes, at + 4, from),
      from: from,
      to: to > bytes.length ? bytes.length : to,
    ));
    at = to + 4;
  }
  return chunks;
}

/// The complete rows of a cut PNG, as a new one.
Uint8List? _repairPng(Uint8List bytes, List<_Chunk> chunks) {
  final header = chunks.firstOrNull;
  if (header == null || header.type != 'IHDR' || header.to - header.from != 13) {
    return null;
  }
  final ihdr = Uint8List.fromList(Uint8List.sublistView(bytes, header.from, header.to));
  final fields = ByteData.sublistView(ihdr);
  final width = fields.getUint32(0);
  final channels = const {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[ihdr[9]];
  final isInterlaced = ihdr[12] != 0;
  if (channels == null || isInterlaced || width * fields.getUint32(4) > 200 * 1000 * 1000) {
    return null;
  }
  final packed = BytesBuilder(copy: false);
  for (final chunk in chunks.where((chunk) => chunk.type == 'IDAT')) {
    packed.add(Uint8List.sublistView(bytes, chunk.from, chunk.to));
  }
  final pixels = const ZLibDecoder().decodeBytes(packed.takeBytes());
  final rowLength = 1 + (width * channels * ihdr[8] + 7) ~/ 8;
  final rows = pixels.length ~/ rowLength;
  if (rows == 0) {
    return null;
  }
  fields.setUint32(4, rows < fields.getUint32(4) ? rows : fields.getUint32(4));

  final output = BytesBuilder(copy: false)..add(Uint8List.sublistView(bytes, 0, 8));
  void write(String type, List<int> data) {
    final body = Uint8List.fromList([...type.codeUnits, ...data]);
    output
      ..add(Uint8List(4)..buffer.asByteData().setUint32(0, data.length))
      ..add(body)
      ..add(Uint8List(4)..buffer.asByteData().setUint32(0, getCrc32(body)));
  }

  write('IHDR', ihdr);
  for (final chunk in chunks.skip(1).takeWhile((chunk) => chunk.type != 'IDAT')) {
    write(chunk.type, Uint8List.sublistView(bytes, chunk.from, chunk.to));
  }
  write('IDAT', const ZLibEncoder().encodeBytes(Uint8List.sublistView(pixels, 0, rows * rowLength), level: 1));
  write('IEND', const []);
  return output.takeBytes();
}
