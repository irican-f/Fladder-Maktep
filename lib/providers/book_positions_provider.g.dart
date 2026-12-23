// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_positions_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(bookPositions)
final bookPositionsProvider = BookPositionsProvider._();

final class BookPositionsProvider extends $FunctionalProvider<BookPositions, BookPositions, BookPositions>
    with $Provider<BookPositions> {
  BookPositionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookPositionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookPositionsHash();

  @$internal
  @override
  $ProviderElement<BookPositions> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  BookPositions create(Ref ref) {
    return bookPositions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookPositions value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<BookPositions>(value));
  }
}

String _$bookPositionsHash() => r'e950ac7f3266c76d365d5e9ff894ea6817e0ea03';

/// [book] with its reading state of this moment: lists loaded earlier can be behind. Falls back to [book] as it is.

@ProviderFor(currentBook)
final currentBookProvider = CurrentBookProvider._();

/// [book] with its reading state of this moment: lists loaded earlier can be behind. Falls back to [book] as it is.

final class CurrentBookProvider
    extends
        $FunctionalProvider<
          Future<BookModel> Function(BookModel book),
          Future<BookModel> Function(BookModel book),
          Future<BookModel> Function(BookModel book)
        >
    with $Provider<Future<BookModel> Function(BookModel book)> {
  /// [book] with its reading state of this moment: lists loaded earlier can be behind. Falls back to [book] as it is.
  CurrentBookProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentBookProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentBookHash();

  @$internal
  @override
  $ProviderElement<Future<BookModel> Function(BookModel book)> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Future<BookModel> Function(BookModel book) create(Ref ref) {
    return currentBook(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Future<BookModel> Function(BookModel book) value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Future<BookModel> Function(BookModel book)>(value),
    );
  }
}

String _$currentBookHash() => r'08ad5ba7932af991016dc1dfe6a1a6460b5778e1';
