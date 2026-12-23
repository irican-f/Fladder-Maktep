// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_reading_mode_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Reading modes chosen by series and by type, kept on the device like the other reader settings.

@ProviderFor(BookReadingModes)
final bookReadingModesProvider = BookReadingModesProvider._();

/// Reading modes chosen by series and by type, kept on the device like the other reader settings.
final class BookReadingModesProvider extends $NotifierProvider<BookReadingModes, BookReadingChoices> {
  /// Reading modes chosen by series and by type, kept on the device like the other reader settings.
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
  Override overrideWithValue(BookReadingChoices value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<BookReadingChoices>(value));
  }
}

String _$bookReadingModesHash() => r'4d54b5c2c2c00bf2bf010fa1fc417f4b89a3f352';

/// Reading modes chosen by series and by type, kept on the device like the other reader settings.

abstract class _$BookReadingModes extends $Notifier<BookReadingChoices> {
  BookReadingChoices build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookReadingChoices, BookReadingChoices>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookReadingChoices, BookReadingChoices>,
              BookReadingChoices,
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

String _$currentBookReadingModeHash() => r'840d98d0bd5c8fe383a3ee123e533807af49ee21';
