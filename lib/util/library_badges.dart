import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';

/// Rail badge per library id: the uppercase initial when another library has the same type (two letters when
/// that initial is also shared within the type), else null.
Map<String, String?> libraryBadges(List<({String id, String name, CollectionType? type})> libraries) {
  String prefix(String name, int length) => String.fromCharCodes(name.trim().runes.take(length)).toUpperCase();

  return {
    for (final library in libraries)
      library.id: () {
        final sameType = libraries.where((other) => other.id != library.id && other.type == library.type);
        final initial = prefix(library.name, 1);
        if (sameType.isEmpty || initial.isEmpty) {
          return null;
        }
        final sharesInitial = sameType.any((other) => prefix(other.name, 1) == initial);
        return sharesInitial ? prefix(library.name, 2) : initial;
      }(),
  };
}
