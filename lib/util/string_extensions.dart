import 'package:path/path.dart' as path;

import 'package:fladder/models/items/item_shared_models.dart';

final RegExp _trailingWhitespace = RegExp(r'\s+$');
final RegExp _initialsSplit = RegExp(r'\s+(?=[A-Z])|\s+|(?=[A-Z])');
final RegExp _invalidFileChars = RegExp(r'[<>:"/\\|?*\x00-\x1F]');
final RegExp _trailingDotsSpaces = RegExp(r'[\. ]+$');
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
    var name = path.basename(this).trim();

    name = name.replaceAll(_invalidFileChars, '_');
    name = name.replaceAll(_trailingDotsSpaces, '');

    if (name.isEmpty) name = 'file';

    if (name.length > 200) name = name.substring(0, 200);

    return name;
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
