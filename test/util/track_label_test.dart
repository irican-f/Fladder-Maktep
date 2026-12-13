import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/track_label.dart';

void main() {
  const fr = (unknown: 'Inconnu', defaultSuffix: '(par défaut)', forcedOnly: 'passages traduits seulement');

  String label(
    String? language, {
    bool isDefault = false,
    bool isForced = false,
    String title = '',
    String locale = 'fr',
  }) => trackLabel(
    language: language,
    title: title,
    isDefault: isDefault,
    isForced: isForced,
    localeLanguage: locale,
    words: fr,
  );

  test('language name in the app language, from any ISO-639 code', () {
    expect(label('fre'), 'Français');
    expect(label('fra'), 'Français');
    expect(label('fr'), 'Français');
    expect(label('jpn'), 'Japonais');
    expect(label('eng', locale: 'en'), 'English');
  });

  test('default and forced suffixes, never the codec', () {
    expect(label('fre', isDefault: true), 'Français (par défaut)');
    expect(label('fre', isForced: true), 'Français, passages traduits seulement');
    expect(label('fre', isDefault: true, isForced: true), 'Français, passages traduits seulement (par défaut)');
  });

  test('unknown language uses the track title, else "Inconnu"', () {
    expect(label('und', title: 'Commentaire'), 'Commentaire');
    expect(label('Unknown'), 'Inconnu');
    expect(label(null), 'Inconnu');
  });

  test('an unlisted code falls back to the code itself', () {
    expect(trackLanguageName('tgl', 'fr'), 'TGL');
  });
}
