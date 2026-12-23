// ignore_for_file: constant_identifier_names

import 'package:intl/intl.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';

final Map<String, NumberFormat> _decimalFormatCache = {};
final Map<String, NumberFormat> _integerFormatCache = {};

NumberFormat _decimalFormat(String locale) =>
    _decimalFormatCache[locale] ??= NumberFormat('#,##0.#', locale);

NumberFormat _integerFormat(String locale) =>
    _integerFormatCache[locale] ??= NumberFormat('#,##0', locale);

extension IntExtension on int? {
  String? get byteFormat {
    final bytes = this;
    if (bytes == null) return null;
    if (bytes == 0) return "- bytes";
    const int KB = 1024;
    const int MB = KB * KB;
    const int GB = MB * KB;

    if (bytes >= GB) {
      return '${(bytes / GB).toStringAsFixed(2)} GB';
    } else if (bytes >= MB) {
      return '${(bytes / MB).toStringAsFixed(2)} MB';
    } else if (bytes >= KB) {
      return '${(bytes / KB).toStringAsFixed(2)} KB';
    } else {
      return '$bytes Bytes';
    }
  }

  /// Localised size with the locale's units and decimal separator ("84 Mo", "1,2 Go").
  String? localizedByteFormat(AppLocalizations l10n) {
    final bytes = this;
    if (bytes == null) return null;
    const int KB = 1024;
    const int MB = KB * KB;
    const int GB = MB * KB;
    if (bytes >= GB) {
      return l10n.sizeGigabytes(_decimalFormat(l10n.localeName).format(bytes / GB));
    }
    if (bytes >= MB) {
      return l10n.sizeMegabytes(_integerFormat(l10n.localeName).format(bytes / MB));
    }
    return l10n.sizeKilobytes(_integerFormat(l10n.localeName).format(bytes / KB));
  }
}
