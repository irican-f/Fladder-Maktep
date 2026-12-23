import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/providers/shared_provider.dart';

part 'repaired_chapters_provider.g.dart';

/// Repaired chapters the user was offered and left aside, by id: they are not offered again. Kept on the device.
@Riverpod(keepAlive: true)
class RepairedChaptersLeft extends _$RepairedChaptersLeft {
  static const _key = 'bookRepairedChaptersLeft';

  @override
  Set<String> build() => {...?ref.read(sharedPreferencesProvider).getStringList(_key)};

  void add(Iterable<String> bookIds) {
    if (!state.containsAll(bookIds)) {
      state = {...state, ...bookIds};
      ref.read(sharedPreferencesProvider).setStringList(_key, state.toList());
    }
  }
}
