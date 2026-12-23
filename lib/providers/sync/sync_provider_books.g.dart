// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_provider_books.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The file of a book on this device, or null.

@ProviderFor(localBook)
final localBookProvider = LocalBookProvider._();

/// The file of a book on this device, or null.

final class LocalBookProvider
    extends
        $FunctionalProvider<
          Future<File?> Function(String bookId),
          Future<File?> Function(String bookId),
          Future<File?> Function(String bookId)
        >
    with $Provider<Future<File?> Function(String bookId)> {
  /// The file of a book on this device, or null.
  LocalBookProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localBookProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localBookHash();

  @$internal
  @override
  $ProviderElement<Future<File?> Function(String bookId)> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Future<File?> Function(String bookId) create(Ref ref) {
    return localBook(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Future<File?> Function(String bookId) value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Future<File?> Function(String bookId)>(value),
    );
  }
}

String _$localBookHash() => r'badfdb38143e45415a56271f1b4f269726cad94e';

/// The books of a series that are on this device or on their way, by id. [bookIds], separated by commas, is for books
/// without a folder of their own.

@ProviderFor(downloadedBooks)
final downloadedBooksProvider = DownloadedBooksFamily._();

/// The books of a series that are on this device or on their way, by id. [bookIds], separated by commas, is for books
/// without a folder of their own.

final class DownloadedBooksProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, SyncedItem>>,
          Map<String, SyncedItem>,
          Stream<Map<String, SyncedItem>>
        >
    with $FutureModifier<Map<String, SyncedItem>>, $StreamProvider<Map<String, SyncedItem>> {
  /// The books of a series that are on this device or on their way, by id. [bookIds], separated by commas, is for books
  /// without a folder of their own.
  DownloadedBooksProvider._({
    required DownloadedBooksFamily super.from,
    required ({String? folderId, String bookIds}) super.argument,
  }) : super(
         retry: null,
         name: r'downloadedBooksProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$downloadedBooksHash();

  @override
  String toString() {
    return r'downloadedBooksProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<Map<String, SyncedItem>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<Map<String, SyncedItem>> create(Ref ref) {
    final argument = this.argument as ({String? folderId, String bookIds});
    return downloadedBooks(ref, folderId: argument.folderId, bookIds: argument.bookIds);
  }

  @override
  bool operator ==(Object other) {
    return other is DownloadedBooksProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$downloadedBooksHash() => r'e2ca3555b3d63daedac78039446510a7c502e919';

/// The books of a series that are on this device or on their way, by id. [bookIds], separated by commas, is for books
/// without a folder of their own.

final class DownloadedBooksFamily extends $Family
    with $FunctionalFamilyOverride<Stream<Map<String, SyncedItem>>, ({String? folderId, String bookIds})> {
  DownloadedBooksFamily._()
    : super(
        retry: null,
        name: r'downloadedBooksProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The books of a series that are on this device or on their way, by id. [bookIds], separated by commas, is for books
  /// without a folder of their own.

  DownloadedBooksProvider call({String? folderId, String bookIds = ''}) =>
      DownloadedBooksProvider._(argument: (folderId: folderId, bookIds: bookIds), from: this);

  @override
  String toString() => r'downloadedBooksProvider';
}
