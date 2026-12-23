import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/util/map_bool_helper.dart';

/// The kind of a book series. JellyBot writes one as a Jellyfin tag, on the series folder and on each book; an admin
/// can correct it there. The order decides when a manual edit left two.
enum BookType {
  manga('Manga'),
  webtoon('Webtoon'),
  manhwa('Manhwa'),
  manhua('Manhua'),
  bd('BD'),
  comics('Comics'),
  lightNovel('Light novel'),
  novel('Roman');

  /// The exact tag in Jellyfin.
  final String tag;
  const BookType(this.tag);

  static final _byTag = {for (final type in values) type.tag.toLowerCase(): type};

  static BookType? fromTag(String tag) => _byTag[tag.trim().toLowerCase()];

  static BookType? fromTags(Iterable<String> tags) {
    final types = tags.map(fromTag).nonNulls.toSet();
    return values.where(types.contains).firstOrNull;
  }

  String label(AppLocalizations l10n) => this == BookType.novel ? l10n.bookTypeNovel : tag;
}

/// The type filter of a books library: it lives in the library's tag filter, among the ordinary tags.
extension BookTypeTags on Map<String, bool> {
  /// Those the library has, in the order of [BookType].
  List<BookType> get bookTypes {
    final types = keys.map(BookType.fromTag).nonNulls.toSet();
    return BookType.values.where(types.contains).toList();
  }

  Set<BookType> get selectedBookTypes => included.map(BookType.fromTag).nonNulls.toSet();

  Map<String, bool> get withoutBookTypes => {
    for (final MapEntry(:key, :value) in entries)
      if (BookType.fromTag(key) == null) key: value,
  };

  Map<String, bool> toggleBookType(BookType type) => _select(type, !selectedBookTypes.contains(type));

  /// Every type, the ordinary tags left as they are.
  Map<String, bool> clearBookTypes() => {
    for (final MapEntry(:key, :value) in entries) key: value && BookType.fromTag(key) == null,
  };

  /// Selects the types [wanted] selects, whatever the case the library writes them in, and even if it doesn't list
  /// them: a link to a type must not open the whole library.
  Map<String, bool> selectBookTypesOf(Map<String, bool> wanted) =>
      wanted.selectedBookTypes.fold(this, (tags, type) => tags._select(type, true));

  Map<String, bool> _select(BookType type, bool selected) => {
    ...this,
    if (selected && !bookTypes.contains(type)) type.tag: true,
    for (final key in keys)
      if (BookType.fromTag(key) == type) key: selected,
  };
}
