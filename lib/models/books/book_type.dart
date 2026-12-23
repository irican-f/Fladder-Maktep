import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/util/map_bool_helper.dart';

/// A Jellyfin tag that JellyBot gives a meaning: a filter of its own, not an ordinary tag.
abstract interface class BookTag {
  /// The exact tag in Jellyfin.
  String get tag;

  String label(AppLocalizations l10n);

  static BookTag? of(String tag) => BookType.fromTag(tag) ?? BookLanguage.fromTag(tag);
}

/// The kind of a book series. JellyBot writes one as a Jellyfin tag, on the series folder and on each book; an admin
/// can correct it there. The order decides when a manual edit left two.
enum BookType implements BookTag {
  manga('Manga'),
  webtoon('Webtoon'),
  manhwa('Manhwa'),
  manhua('Manhua'),
  bd('BD'),
  comics('Comics'),
  lightNovel('Light novel'),
  novel('Roman');

  @override
  final String tag;
  const BookType(this.tag);

  static final _byTag = {for (final type in values) type.tag.toLowerCase(): type};

  static BookType? fromTag(String tag) => _byTag[tag.trim().toLowerCase()];

  static BookType? fromTags(Iterable<String> tags) {
    final types = tags.map(fromTag).nonNulls.toSet();
    return values.where(types.contains).firstOrNull;
  }

  @override
  String label(AppLocalizations l10n) => this == BookType.novel ? l10n.bookTypeNovel : tag;
}

/// The language of a book, a tag beside its type. A series in two languages is two folders, "Solo Leveling" and
/// "Solo Leveling (EN)".
enum BookLanguage implements BookTag {
  french('Français', 'fr'),
  english('Anglais', 'en');

  @override
  final String tag;

  /// What JellyBot calls it.
  final String code;
  const BookLanguage(this.tag, this.code);

  static final _mark = RegExp(r'\s*\(EN\)', caseSensitive: false);

  static BookLanguage? fromTag(String tag) =>
      values.where((language) => language.tag.toLowerCase() == tag.trim().toLowerCase()).firstOrNull;

  static BookLanguage? fromCode(String? code) => values.where((language) => language.code == code).firstOrNull;

  /// From the tags, else from the mark in [name]: not every request brings the tags.
  static BookLanguage? of(Iterable<String> tags, String name) =>
      tags.map(fromTag).nonNulls.firstOrNull ?? (_mark.hasMatch(name) ? english : null);

  /// "Solo Leveling" for "Solo Leveling (EN)".
  static String withoutMark(String name) => name.replaceAll(_mark, '').trim();

  @override
  String label(AppLocalizations l10n) => switch (this) {
    french => l10n.bookLanguageFrench,
    english => l10n.bookLanguageEnglish,
  };

  String readIn(AppLocalizations l10n) => switch (this) {
    french => l10n.bookReadInFrench,
    english => l10n.bookReadInEnglish,
  };
}

/// The type and language filters of a books library: they live in the library's tag filter, among the ordinary tags.
extension BookTagFilters on Map<String, bool> {
  /// Those the library has, in the order of [BookType].
  List<BookType> get bookTypes => BookType.values.where(_bookTags.contains).toList();

  List<BookLanguage> get bookLanguages => BookLanguage.values.where(_bookTags.contains).toList();

  Set<BookTag> get _bookTags => keys.map(BookTag.of).nonNulls.toSet();

  Set<BookTag> get selectedBookTags => included.map(BookTag.of).nonNulls.toSet();

  Set<BookType> get selectedBookTypes => selectedBookTags.whereType<BookType>().toSet();

  Set<BookLanguage> get selectedBookLanguages => selectedBookTags.whereType<BookLanguage>().toSet();

  Map<String, bool> get withoutBookTags => {
    for (final MapEntry(:key, :value) in entries)
      if (BookTag.of(key) == null) key: value,
  };

  Map<String, bool> toggleBookTag(BookTag tag) => _select(tag, !selectedBookTags.contains(tag));

  /// Every type, or every language; the other tags are left as they are.
  Map<String, bool> clearBookTags<T extends BookTag>() => {
    for (final MapEntry(:key, :value) in entries) key: value && BookTag.of(key) is! T,
  };

  /// Selects the types and languages [wanted] selects, whatever the case the library writes them in, and even if it
  /// doesn't list them: a link to a type must not open the whole library.
  Map<String, bool> selectBookTagsOf(Map<String, bool> wanted) =>
      wanted.selectedBookTags.fold(this, (tags, tag) => tags._select(tag, true));

  Map<String, bool> _select(BookTag tag, bool selected) => {
    ...this,
    if (selected && !_bookTags.contains(tag)) tag.tag: true,
    for (final key in keys)
      if (BookTag.of(key) == tag) key: selected,
  };
}
