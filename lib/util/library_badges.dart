import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';

/// Rail badge per library id: the uppercase initial when another library has the same type (two letters when
/// that initial is also shared within the type), else null.
Map<String, String?> libraryBadges(List<({String id, String name, CollectionType? type})> libraries) {
  if (libraries.isEmpty) return const {};

  String prefix(String name, int length) => String.fromCharCodes(name.trim().runes.take(length)).toUpperCase();

  final typeCounts = <CollectionType?, int>{};
  final initialCounts = <(CollectionType?, String), int>{};
  final initials = List<String>.filled(libraries.length, '');

  for (var i = 0; i < libraries.length; i++) {
    final lib = libraries[i];
    final initial = prefix(lib.name, 1);
    initials[i] = initial;
    typeCounts[lib.type] = (typeCounts[lib.type] ?? 0) + 1;
    if (initial.isNotEmpty) {
      final key = (lib.type, initial);
      initialCounts[key] = (initialCounts[key] ?? 0) + 1;
    }
  }

  final result = <String, String?>{};
  for (var i = 0; i < libraries.length; i++) {
    final lib = libraries[i];
    final initial = initials[i];
    if ((typeCounts[lib.type] ?? 0) <= 1 || initial.isEmpty) {
      result[lib.id] = null;
    } else if ((initialCounts[(lib.type, initial)] ?? 0) > 1) {
      result[lib.id] = prefix(lib.name, 2);
    } else {
      result[lib.id] = initial;
    }
  }
  return result;
}
