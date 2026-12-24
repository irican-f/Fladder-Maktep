import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/views_provider.dart';

part 'books_page_provider.g.dart';

@Riverpod(keepAlive: true)
bool hasBooksLibrary(Ref ref) =>
    ref.watch(viewsProvider.select((value) => value.views.any((view) => view.collectionType == CollectionType.books)));

/// The page Livres is on, and this account has books.
@Riverpod(keepAlive: true)
bool showsBooksPage(Ref ref) =>
    ref.watch(homeSettingsProvider.select((value) => value.booksPage)) && ref.watch(hasBooksLibraryProvider);

/// The page Livres has nothing to show any more: its setting went off, or this account turns out to have no books.
@Riverpod(keepAlive: true)
bool booksPageIsGone(Ref ref) =>
    !ref.watch(homeSettingsProvider.select((value) => value.booksPage)) ||
    ref.watch(viewsProvider.select((value) => value.views.isNotEmpty)) && !ref.watch(hasBooksLibraryProvider);

/// Whether Livres, and not the Accueil, was the last of the two shown. Of the device: the same whoever signs in, and
/// never sent to the server.
@Riverpod(keepAlive: true)
class LastPageIsBooks extends _$LastPageIsBooks {
  static const _key = 'lastPageIsBooks';

  @override
  bool build() => ref.read(sharedPreferencesProvider).getBool(_key) ?? false;

  void remember(bool isBooks) {
    if (state != isBooks) {
      state = isBooks;
      ref.read(sharedPreferencesProvider).setBool(_key, isBooks);
    }
  }
}

/// The app opens on Livres. Known before the libraries are: an account without books is sent to the Accueil once they
/// are there.
@Riverpod(keepAlive: true)
bool opensOnBooks(Ref ref) {
  final (isOn, reopens) = ref.watch(homeSettingsProvider.select((value) => (value.booksPage, value.reopenLastPage)));
  return isOn && reopens && ref.watch(lastPageIsBooksProvider);
}
