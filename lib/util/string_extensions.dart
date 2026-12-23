import 'package:fladder/models/items/item_shared_models.dart';

final RegExp _trailingWhitespace = RegExp(r'\s+$');
final RegExp _initialsSplit = RegExp(r'\s+(?=[A-Z])|\s+|(?=[A-Z])');
final RegExp _pathSep = RegExp(r'[\\/]+');

extension StringExtensions on String {
  String capitalize() {
    if (isEmpty) return '';
    return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
  }

  String rtrim([String? chars]) {
    final pattern = chars != null ? RegExp('[$chars]+\$') : _trailingWhitespace;
    return replaceAll(pattern, '');
  }

  String maxLength({int limitTo = 75}) {
    if (isEmpty) return this;
    if (length > limitTo) {
      return "${substring(0, limitTo.clamp(0, length))}...";
    } else {
      return substring(0, limitTo.clamp(0, length));
    }
  }

  String getInitials({int limitTo = 2}) {
    if (isEmpty) return "";

    final split = trim().split(_initialsSplit);
    final buffer = StringBuffer();
    var written = 0;
    for (var i = 0; i < split.length && written < limitTo; i++) {
      final w = split[i];
      if (w.isNotEmpty) {
        buffer.write(w[0]);
        written++;
      }
    }

    return buffer.toString();
  }

  String toUpperCaseSplit({RegExp? regExp}) {
    if (isEmpty) return '';
    final sb = StringBuffer();
    if (regExp == null) {
      sb.write(this[0].toUpperCase());
      for (var i = 1; i < length; i++) {
        final code = codeUnitAt(i);
        // Uppercase ASCII letter 'A'..'Z'
        if (code >= 65 && code <= 90) {
          sb.write(' ');
          sb.writeCharCode(code);
        } else {
          sb.writeCharCode(code);
        }
      }
      return sb.toString();
    }

    for (var i = 0; i < length; i++) {
      final ch = this[i];
      if (i == 0) {
        sb.write(ch.toUpperCase());
      } else {
        final upper = ch.toUpperCase();
        if (upper == ch && regExp.hasMatch(ch)) {
          sb.write(' ');
          sb.write(upper);
        } else {
          sb.write(ch);
        }
      }
    }

    return sb.toString();
  }

  String get sanitizedFileName {
    // Extract basename after last '/' or '\' (ignoring trailing slashes), trim, replace invalid
    // filename chars with '_', strip trailing dots/spaces, and cap at 200 chars in one pass.
    var end = length;
    while (end > 0) {
      final cu = codeUnitAt(end - 1);
      if (cu != 47 && cu != 92) break;
      end--;
    }
    var start = end;
    while (start > 0) {
      final cu = codeUnitAt(start - 1);
      if (cu == 47 || cu == 92) break;
      start--;
    }
    final base = substring(start, end).trim();
    if (base.isEmpty) return 'file';

    final limit = base.length > 200 ? 200 : base.length;
    var sb = StringBuffer();
    var modified = base.length > 200;
    for (var i = 0; i < limit; i++) {
      final c = base.codeUnitAt(i);
      final invalid = c <= 0x1F ||
          c == 60 || // <
          c == 62 || // >
          c == 58 || // :
          c == 34 || // "
          c == 47 || // /
          c == 92 || // \
          c == 124 || // |
          c == 63 || // ?
          c == 42; // *
      if (invalid) {
        sb.writeCharCode(95); // '_'
        modified = true;
      } else {
        sb.writeCharCode(c);
      }
    }
    var name = modified ? sb.toString() : base;
    var trimEnd = name.length;
    while (trimEnd > 0) {
      final cu = name.codeUnitAt(trimEnd - 1);
      if (cu != 46 && cu != 32) break;
      trimEnd--;
    }
    if (trimEnd == 0) return 'file';
    return trimEnd == name.length ? name : name.substring(0, trimEnd);
  }

  /// Supports both Linux and Windows server path separators as referenced in [path.separator].
  /// Instead of the [path.basename] method, which returns the last part of the path for the current client platform.
  String get universalBasename {
    final parts = split(_pathSep);
    for (var i = parts.length - 1; i >= 0; i--) {
      if (parts[i].isNotEmpty) return parts[i];
    }
    return '';
  }
}

extension ListExtensions on List<String> {
  String flatString({int count = 3}) {
    return take(3).map((e) => e.capitalize()).join(" | ");
  }
}

extension GenreExtensions on List<GenreItems> {
  String flatString({int count = 3}) {
    return take(3).map((e) => e.name.capitalize()).join(" | ");
  }
}

extension StringListExtension on List<String?> {
  String get detailsTitle {
    return nonNulls.join(" ● ");
  }
}
