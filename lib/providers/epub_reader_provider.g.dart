// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'epub_reader_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Downloads and parses a book, in memory only. Fails with an [EpubException] when the file itself is the problem.

@ProviderFor(epubFile)
final epubFileProvider = EpubFileFamily._();

/// Downloads and parses a book, in memory only. Fails with an [EpubException] when the file itself is the problem.

final class EpubFileProvider extends $FunctionalProvider<AsyncValue<EpubFile>, EpubFile, FutureOr<EpubFile>>
    with $FutureModifier<EpubFile>, $FutureProvider<EpubFile> {
  /// Downloads and parses a book, in memory only. Fails with an [EpubException] when the file itself is the problem.
  EpubFileProvider._({required EpubFileFamily super.from, required String super.argument})
    : super(
        retry: null,
        name: r'epubFileProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$epubFileHash();

  @override
  String toString() {
    return r'epubFileProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<EpubFile> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<EpubFile> create(Ref ref) {
    final argument = this.argument as String;
    return epubFile(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is EpubFileProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$epubFileHash() => r'e34c6288c311767b265c88c258faf2b5f294ed0b';

/// Downloads and parses a book, in memory only. Fails with an [EpubException] when the file itself is the problem.

final class EpubFileFamily extends $Family with $FunctionalFamilyOverride<FutureOr<EpubFile>, String> {
  EpubFileFamily._()
    : super(
        retry: null,
        name: r'epubFileProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Downloads and parses a book, in memory only. Fails with an [EpubException] when the file itself is the problem.

  EpubFileProvider call(String itemId) => EpubFileProvider._(argument: itemId, from: this);

  @override
  String toString() => r'epubFileProvider';
}

/// Reports the reading position of one book. [isReread] is its state when it was opened. Nothing is sent in incognito mode.

@ProviderFor(epubProgress)
final epubProgressProvider = EpubProgressFamily._();

/// Reports the reading position of one book. [isReread] is its state when it was opened. Nothing is sent in incognito mode.

final class EpubProgressProvider extends $FunctionalProvider<EpubProgress, EpubProgress, EpubProgress>
    with $Provider<EpubProgress> {
  /// Reports the reading position of one book. [isReread] is its state when it was opened. Nothing is sent in incognito mode.
  EpubProgressProvider._({required EpubProgressFamily super.from, required (String, bool) super.argument})
    : super(
        retry: null,
        name: r'epubProgressProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$epubProgressHash();

  @override
  String toString() {
    return r'epubProgressProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<EpubProgress> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  EpubProgress create(Ref ref) {
    final argument = this.argument as (String, bool);
    return epubProgress(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EpubProgress value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<EpubProgress>(value));
  }

  @override
  bool operator ==(Object other) {
    return other is EpubProgressProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$epubProgressHash() => r'92529cff5b4e59db30f6b70de093bf4044d62ebd';

/// Reports the reading position of one book. [isReread] is its state when it was opened. Nothing is sent in incognito mode.

final class EpubProgressFamily extends $Family with $FunctionalFamilyOverride<EpubProgress, (String, bool)> {
  EpubProgressFamily._()
    : super(
        retry: null,
        name: r'epubProgressProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Reports the reading position of one book. [isReread] is its state when it was opened. Nothing is sent in incognito mode.

  EpubProgressProvider call(String itemId, bool isReread) =>
      EpubProgressProvider._(argument: (itemId, isReread), from: this);

  @override
  String toString() => r'epubProgressProvider';
}

@ProviderFor(EpubReaderPreferences)
final epubReaderPreferencesProvider = EpubReaderPreferencesProvider._();

final class EpubReaderPreferencesProvider extends $NotifierProvider<EpubReaderPreferences, EpubReaderSettings> {
  EpubReaderPreferencesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'epubReaderPreferencesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$epubReaderPreferencesHash();

  @$internal
  @override
  EpubReaderPreferences create() => EpubReaderPreferences();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EpubReaderSettings value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<EpubReaderSettings>(value));
  }
}

String _$epubReaderPreferencesHash() => r'f17d03d50e938224bf950df57eaa02963124610e';

abstract class _$EpubReaderPreferences extends $Notifier<EpubReaderSettings> {
  EpubReaderSettings build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<EpubReaderSettings, EpubReaderSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<EpubReaderSettings, EpubReaderSettings>,
              EpubReaderSettings,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
