/// Plain track names for the player: "Français (par défaut)", "Français, passages traduits seulement".
/// Codec and format stay out; they belong to the technical info.
library;

/// Language names by ISO-639 code (1, 2/T and 2/B). French and English only: the app ships in those two.
/// ponytail: a short table of common languages; an unlisted code falls back to the code itself.
const List<({Set<String> codes, String fr, String en})> _languages = [
  (codes: {'fr', 'fra', 'fre'}, fr: 'Français', en: 'French'),
  (codes: {'en', 'eng'}, fr: 'Anglais', en: 'English'),
  (codes: {'ja', 'jpn'}, fr: 'Japonais', en: 'Japanese'),
  (codes: {'es', 'spa'}, fr: 'Espagnol', en: 'Spanish'),
  (codes: {'de', 'deu', 'ger'}, fr: 'Allemand', en: 'German'),
  (codes: {'it', 'ita'}, fr: 'Italien', en: 'Italian'),
  (codes: {'pt', 'por'}, fr: 'Portugais', en: 'Portuguese'),
  (codes: {'ru', 'rus'}, fr: 'Russe', en: 'Russian'),
  (codes: {'zh', 'zho', 'chi'}, fr: 'Chinois', en: 'Chinese'),
  (codes: {'ko', 'kor'}, fr: 'Coréen', en: 'Korean'),
  (codes: {'ar', 'ara'}, fr: 'Arabe', en: 'Arabic'),
  (codes: {'nl', 'nld', 'dut'}, fr: 'Néerlandais', en: 'Dutch'),
  (codes: {'sv', 'swe'}, fr: 'Suédois', en: 'Swedish'),
  (codes: {'no', 'nor', 'nb', 'nob', 'nn', 'nno'}, fr: 'Norvégien', en: 'Norwegian'),
  (codes: {'da', 'dan'}, fr: 'Danois', en: 'Danish'),
  (codes: {'fi', 'fin'}, fr: 'Finnois', en: 'Finnish'),
  (codes: {'pl', 'pol'}, fr: 'Polonais', en: 'Polish'),
  (codes: {'tr', 'tur'}, fr: 'Turc', en: 'Turkish'),
  (codes: {'uk', 'ukr'}, fr: 'Ukrainien', en: 'Ukrainian'),
  (codes: {'he', 'heb'}, fr: 'Hébreu', en: 'Hebrew'),
  (codes: {'hi', 'hin'}, fr: 'Hindi', en: 'Hindi'),
  (codes: {'th', 'tha'}, fr: 'Thaï', en: 'Thai'),
  (codes: {'vi', 'vie'}, fr: 'Vietnamien', en: 'Vietnamese'),
  (codes: {'cs', 'ces', 'cze'}, fr: 'Tchèque', en: 'Czech'),
  (codes: {'el', 'ell', 'gre'}, fr: 'Grec', en: 'Greek'),
  (codes: {'hu', 'hun'}, fr: 'Hongrois', en: 'Hungarian'),
  (codes: {'ro', 'ron', 'rum'}, fr: 'Roumain', en: 'Romanian'),
  (codes: {'id', 'ind'}, fr: 'Indonésien', en: 'Indonesian'),
  (codes: {'ms', 'msa', 'may'}, fr: 'Malais', en: 'Malay'),
  (codes: {'fa', 'fas', 'per'}, fr: 'Persan', en: 'Persian'),
  (codes: {'ca', 'cat'}, fr: 'Catalan', en: 'Catalan'),
  (codes: {'hr', 'hrv'}, fr: 'Croate', en: 'Croatian'),
  (codes: {'sr', 'srp'}, fr: 'Serbe', en: 'Serbian'),
  (codes: {'bg', 'bul'}, fr: 'Bulgare', en: 'Bulgarian'),
  (codes: {'sk', 'slk', 'slo'}, fr: 'Slovaque', en: 'Slovak'),
  (codes: {'ta', 'tam'}, fr: 'Tamoul', en: 'Tamil'),
];

/// The words the label needs, from the app's localizations.
typedef TrackLabelWords = ({String unknown, String defaultSuffix, String forcedOnly});

/// The language's name in the app's language ([localeLanguage] is "fr" or anything else for English).
/// Unknown or missing language gives [fallback] when set, else null.
String? trackLanguageName(String? code, String localeLanguage, {String? fallback}) {
  final normalized = code?.trim().toLowerCase() ?? '';
  if (normalized.isEmpty || normalized == 'und' || normalized == 'unknown') {
    return fallback;
  }
  for (final language in _languages) {
    if (language.codes.contains(normalized)) {
      return localeLanguage == 'fr' ? language.fr : language.en;
    }
  }
  return normalized.toUpperCase();
}

/// "Français", "Français (par défaut)", "Français, passages traduits seulement". A track with no known
/// language uses its own [title] when it has one.
String trackLabel({
  required String? language,
  required String title,
  required bool isDefault,
  required bool isForced,
  required String localeLanguage,
  required TrackLabelWords words,
}) {
  final name =
      trackLanguageName(language, localeLanguage, fallback: title.trim().isNotEmpty ? title.trim() : null) ??
      words.unknown;
  return [isForced ? '$name, ${words.forcedOnly}' : name, if (isDefault) words.defaultSuffix].join(' ');
}
