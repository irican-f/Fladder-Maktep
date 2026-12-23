import 'package:collection/collection.dart';

extension MapExtensions<T> on Map<T, bool> {
  Map<T, bool> toggleKey(T wantedKey) {
    return map((key, value) => MapEntry(key, wantedKey == key ? !value : value));
  }

  Map<T, bool> setKey(T? wantedKey, bool enable, {bool addIfNotExists = false}) {
    final hasKey = containsKey(wantedKey);
    final newMap = map((key, value) => MapEntry(key, wantedKey == key ? enable : value));
    if (!hasKey && addIfNotExists && wantedKey != null) {
      newMap[wantedKey] = enable;
    }
    return newMap;
  }

  Map<T, bool> setKeys(Iterable<T?> wantedKey, bool enable) {
    final tempMap = Map<T, bool>.of(this);
    for (final element in wantedKey) {
      if (element != null && tempMap.containsKey(element)) {
        tempMap[element] = enable;
      }
    }
    return tempMap;
  }

  Map<T, bool> setAll(bool toggle) {
    return map((key, value) => MapEntry(key, toggle));
  }

  List<T> get included {
    return entries.where((entry) => entry.value).map((entry) => entry.key).toList();
  }

  List<T> get notIncluded {
    return entries.where((entry) => !entry.value).map((entry) => entry.key).toList();
  }

  Map<T, bool> get enabledFirst {
    final enabled = Map<T, bool>.from(this)..removeWhere((key, value) => !value);
    final disabled = Map<T, bool>.from(this)..removeWhere((key, value) => value);

    return enabled..addAll(disabled);
  }

  bool get hasEnabled => values.any((element) => element == true);

  //Replaces only keys that exist with the new values
  Map<T, bool> replaceMap(Map<T, bool> oldMap, {bool enabledOnly = false, bool Function(T key1, T key2)? comparison}) {
    if (oldMap.isEmpty) return this;

    Map<T, bool> result = {};

    if (comparison != null) {
      forEach((key, value) {
        final matchingKey = oldMap.keys.firstWhereOrNull((oldKey) => comparison(key, oldKey));
        if (matchingKey != null) {
          if (enabledOnly) {
            if (oldMap[matchingKey] == true) {
              result[key] = true;
            } else {
              result[key] = value;
            }
          } else {
            result[key] = oldMap[matchingKey] ?? false;
          }
        } else {
          result[key] = value;
        }
      });
      return result;
    }

    forEach((key, value) {
      if (enabledOnly) {
        if (oldMap[key] == true) {
          result[key] = true;
        } else {
          result[key] = value;
        }
      } else {
        result[key] = oldMap[key] ?? false;
      }
    });

    return result;
  }

  Map<T, bool> sortByKey(String Function(T value) keySelector) {
    final keyed = [for (final entry in entries) (entry: entry, sortKey: keySelector(entry.key))]
      ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    return {for (final item in keyed) item.entry.key: item.entry.value};
  }
}

extension MapExtensionsGeneric<K, V> on Map<K, V> {
  Map<K, V> setKey(K? wantedKey, V newValue) {
    return map((key, value) => MapEntry(key, key == wantedKey ? newValue : value));
  }

  Map<K, V> setKeys(Iterable<K?> wantedKey, V value) {
    final tempMap = Map<K, V>.of(this);
    for (final element in wantedKey) {
      if (element != null && tempMap.containsKey(element)) {
        tempMap[element] = value;
      }
    }
    return tempMap;
  }
}
