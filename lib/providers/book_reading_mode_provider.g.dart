// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_reading_mode_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Reading mode of each series, kept on the device by folder id, or book id for a book alone. A series without one
/// follows its type, else the global direction.

@ProviderFor(BookReadingModes)
final bookReadingModesProvider = BookReadingModesProvider._();

/// Reading mode of each series, kept on the device by folder id, or book id for a book alone. A series without one
/// follows its type, else the global direction.
final class BookReadingModesProvider extends $NotifierProvider<BookReadingModes, Map<String, BookReadingMode>> {
  /// Reading mode of each series, kept on the device by folder id, or book id for a book alone. A series without one
  /// follows its type, else the global direction.
  BookReadingModesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookReadingModesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookReadingModesHash();

  @$internal
  @override
  BookReadingModes create() => BookReadingModes();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, BookReadingMode> value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<Map<String, BookReadingMode>>(value));
  }
}

String _$bookReadingModesHash() => r'94cc1e8861550c2ed2183f3f2db09955a1abbfb8';

/// Reading mode of each series, kept on the device by folder id, or book id for a book alone. A series without one
/// follows its type, else the global direction.

abstract class _$BookReadingModes extends $Notifier<Map<String, BookReadingMode>> {
  Map<String, BookReadingMode> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Map<String, BookReadingMode>, Map<String, BookReadingMode>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Map<String, BookReadingMode>, Map<String, BookReadingMode>>,
              Map<String, BookReadingMode>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Mode of the book being read.

@ProviderFor(currentBookReadingMode)
final currentBookReadingModeProvider = CurrentBookReadingModeProvider._();

/// Mode of the book being read.

final class CurrentBookReadingModeProvider
    extends $FunctionalProvider<BookReadingMode, BookReadingMode, BookReadingMode>
    with $Provider<BookReadingMode> {
  /// Mode of the book being read.
  CurrentBookReadingModeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentBookReadingModeProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentBookReadingModeHash();

  @$internal
  @override
  $ProviderElement<BookReadingMode> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  BookReadingMode create(Ref ref) {
    return currentBookReadingMode(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookReadingMode value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<BookReadingMode>(value));
  }
}

String _$currentBookReadingModeHash() => r'4da3409e48697ce9fb82fda4b9210f4b238604de';
