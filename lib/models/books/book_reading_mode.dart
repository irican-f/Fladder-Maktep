import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';

enum BookReadingMode {
  leftToRight,
  rightToLeft,
  vertical;

  ReadDirection get direction => this == rightToLeft ? ReadDirection.rightToLeft : ReadDirection.leftToRight;

  /// Built-in default of a type.
  static BookReadingMode ofType(BookType type) => switch (type) {
    BookType.manga => rightToLeft,
    BookType.webtoon => vertical,
    _ => leftToRight,
  };

  static BookReadingMode of(ReadDirection direction) => switch (direction) {
    ReadDirection.leftToRight => leftToRight,
    ReadDirection.rightToLeft => rightToLeft,
  };
}

/// What the user chose, and what the page shapes told. A series is known by its folder id, or its book id when it is a
/// single book.
class BookReadingChoices {
  const BookReadingChoices({this.series = const {}, this.types = const {}, this.strips = const {}});

  final Map<String, BookReadingMode> series;

  /// Defaults changed by the user; the null type stands for the books without one.
  final Map<BookType?, BookReadingMode> types;

  /// Series without a type whose pages looked like a webtoon.
  final Set<String> strips;

  /// Mode of a type for any series without a choice; null for books without a type while the page shapes decide.
  BookReadingMode? ofType(BookType? type) => types[type] ?? (type == null ? null : BookReadingMode.ofType(type));

  /// Whether the page shapes of a series without a type would change nothing.
  bool isDecided(String series) => this.series.containsKey(series) || ofType(null) != null || strips.contains(series);

  /// The first that exists: the choice for this series, the user's default for its type, the built-in default. Without a
  /// type, the last one is the page shapes, then [fallback].
  BookReadingMode resolve(String? series, BookType? type, {required ReadDirection fallback}) =>
      this.series[series] ??
      ofType(type) ??
      (strips.contains(series) ? BookReadingMode.vertical : BookReadingMode.of(fallback));

  BookReadingChoices copyWith({
    Map<String, BookReadingMode>? series,
    Map<BookType?, BookReadingMode>? types,
    Set<String>? strips,
  }) => BookReadingChoices(series: series ?? this.series, types: types ?? this.types, strips: strips ?? this.strips);
}
