import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/books/epub/epub_reader_settings.dart';

void main() {
  test('settings survive a restart', () {
    const settings = EpubReaderSettings(fontSize: 24, colors: EpubColors.sepia, margins: EpubMargins.large);
    expect(EpubReaderSettings.fromJson(settings.toJson()), settings);
  });

  test('damaged or older settings fall back to the defaults', () {
    const defaults = EpubReaderSettings();
    expect(EpubReaderSettings.fromJson(null), defaults);
    expect(EpubReaderSettings.fromJson('nonsense'), defaults);
    expect(EpubReaderSettings.fromJson('{"colors":"pink","fontSize":500}').fontSize, EpubReaderSettings.maxFontSize);
  });
}
