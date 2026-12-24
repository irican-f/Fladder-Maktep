// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'books_page_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(hasBooksLibrary)
final hasBooksLibraryProvider = HasBooksLibraryProvider._();

final class HasBooksLibraryProvider extends $FunctionalProvider<bool, bool, bool> with $Provider<bool> {
  HasBooksLibraryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hasBooksLibraryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hasBooksLibraryHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return hasBooksLibrary(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<bool>(value));
  }
}

String _$hasBooksLibraryHash() => r'89feedffc01a3572efeab190cfd1200df741b389';

/// The page Livres is on, and this account has books.

@ProviderFor(showsBooksPage)
final showsBooksPageProvider = ShowsBooksPageProvider._();

/// The page Livres is on, and this account has books.

final class ShowsBooksPageProvider extends $FunctionalProvider<bool, bool, bool> with $Provider<bool> {
  /// The page Livres is on, and this account has books.
  ShowsBooksPageProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'showsBooksPageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$showsBooksPageHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return showsBooksPage(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<bool>(value));
  }
}

String _$showsBooksPageHash() => r'5730c64c67da37a2060abca88a50e62b76535802';

/// The page Livres has nothing to show any more: its setting went off, or this account turns out to have no books.

@ProviderFor(booksPageIsGone)
final booksPageIsGoneProvider = BooksPageIsGoneProvider._();

/// The page Livres has nothing to show any more: its setting went off, or this account turns out to have no books.

final class BooksPageIsGoneProvider extends $FunctionalProvider<bool, bool, bool> with $Provider<bool> {
  /// The page Livres has nothing to show any more: its setting went off, or this account turns out to have no books.
  BooksPageIsGoneProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'booksPageIsGoneProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$booksPageIsGoneHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return booksPageIsGone(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<bool>(value));
  }
}

String _$booksPageIsGoneHash() => r'a68d1bb8071516ae89f8c985690371d5a984a535';

/// Whether Livres, and not the Accueil, was the last of the two shown. Of the device: the same whoever signs in, and
/// never sent to the server.

@ProviderFor(LastPageIsBooks)
final lastPageIsBooksProvider = LastPageIsBooksProvider._();

/// Whether Livres, and not the Accueil, was the last of the two shown. Of the device: the same whoever signs in, and
/// never sent to the server.
final class LastPageIsBooksProvider extends $NotifierProvider<LastPageIsBooks, bool> {
  /// Whether Livres, and not the Accueil, was the last of the two shown. Of the device: the same whoever signs in, and
  /// never sent to the server.
  LastPageIsBooksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lastPageIsBooksProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lastPageIsBooksHash();

  @$internal
  @override
  LastPageIsBooks create() => LastPageIsBooks();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<bool>(value));
  }
}

String _$lastPageIsBooksHash() => r'3324c339bf3357ebeacfdf86d415152c13bd7267';

/// Whether Livres, and not the Accueil, was the last of the two shown. Of the device: the same whoever signs in, and
/// never sent to the server.

abstract class _$LastPageIsBooks extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<bool, bool>, bool, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}

/// The app opens on Livres. Known before the libraries are: an account without books is sent to the Accueil once they
/// are there.

@ProviderFor(opensOnBooks)
final opensOnBooksProvider = OpensOnBooksProvider._();

/// The app opens on Livres. Known before the libraries are: an account without books is sent to the Accueil once they
/// are there.

final class OpensOnBooksProvider extends $FunctionalProvider<bool, bool, bool> with $Provider<bool> {
  /// The app opens on Livres. Known before the libraries are: an account without books is sent to the Accueil once they
  /// are there.
  OpensOnBooksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'opensOnBooksProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$opensOnBooksHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return opensOnBooks(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<bool>(value));
  }
}

String _$opensOnBooksHash() => r'829e4f942dfe0e69d38b4c161f8b14548f3b6b15';
