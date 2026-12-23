import 'dart:convert';

enum EpubColors { light, dark, sepia }

/// Side margins, as the widest column of text; narrow screens use their full width.
enum EpubMargins {
  small(1000),
  medium(760),
  large(560);

  final double maxWidth;
  const EpubMargins(this.maxWidth);
}

/// How EPUBs are shown on this device.
class EpubReaderSettings {
  static const minFontSize = 12;
  static const maxFontSize = 40;
  static const fontSizeStep = 2;

  final int fontSize;
  final EpubColors colors;
  final EpubMargins margins;

  const EpubReaderSettings({this.fontSize = 18, this.colors = EpubColors.dark, this.margins = EpubMargins.medium});

  EpubReaderSettings copyWith({int? fontSize, EpubColors? colors, EpubMargins? margins}) => EpubReaderSettings(
    fontSize: (fontSize ?? this.fontSize).clamp(minFontSize, maxFontSize),
    colors: colors ?? this.colors,
    margins: margins ?? this.margins,
  );

  String toJson() => jsonEncode({'fontSize': fontSize, 'colors': colors.name, 'margins': margins.name});

  /// Defaults for whatever is missing or unknown.
  factory EpubReaderSettings.fromJson(String? source) {
    const defaults = EpubReaderSettings();
    try {
      final map = jsonDecode(source ?? '{}') as Map<String, dynamic>;
      return defaults.copyWith(
        fontSize: map['fontSize'] as int?,
        colors: EpubColors.values.asNameMap()[map['colors']],
        margins: EpubMargins.values.asNameMap()[map['margins']],
      );
    } catch (_) {
      return defaults;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is EpubReaderSettings && other.fontSize == fontSize && other.colors == colors && other.margins == margins;

  @override
  int get hashCode => Object.hash(fontSize, colors, margins);
}
