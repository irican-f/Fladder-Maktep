// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_address_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Where the downloader keeps the paused downloads, for the next start.

@ProviderFor(pausedDownloads)
final pausedDownloadsProvider = PausedDownloadsProvider._();

/// Where the downloader keeps the paused downloads, for the next start.

final class PausedDownloadsProvider
    extends
        $FunctionalProvider<
          PersistentStorage,
          PersistentStorage,
          PersistentStorage
        >
    with $Provider<PersistentStorage> {
  /// Where the downloader keeps the paused downloads, for the next start.
  PausedDownloadsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pausedDownloadsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pausedDownloadsHash();

  @$internal
  @override
  $ProviderElement<PersistentStorage> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PersistentStorage create(Ref ref) {
    return pausedDownloads(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PersistentStorage value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PersistentStorage>(value),
    );
  }
}

String _$pausedDownloadsHash() => r'3148a0351c5c62fb7a5c57802f86de8ed351df41';

@ProviderFor(serverAddress)
final serverAddressProvider = ServerAddressProvider._();

final class ServerAddressProvider
    extends $FunctionalProvider<ServerAddress, ServerAddress, ServerAddress>
    with $Provider<ServerAddress> {
  ServerAddressProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'serverAddressProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$serverAddressHash();

  @$internal
  @override
  $ProviderElement<ServerAddress> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ServerAddress create(Ref ref) {
    return serverAddress(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ServerAddress value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ServerAddress>(value),
    );
  }
}

String _$serverAddressHash() => r'c446d888a3543863124283bb80927a145c8c0bd6';

/// One account for each server of this device that does not answer, while the device does have a network. Asked again
/// until they all do.

@ProviderFor(unreachableAccounts)
final unreachableAccountsProvider = UnreachableAccountsProvider._();

/// One account for each server of this device that does not answer, while the device does have a network. Asked again
/// until they all do.

final class UnreachableAccountsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<AccountModel>>,
          List<AccountModel>,
          FutureOr<List<AccountModel>>
        >
    with
        $FutureModifier<List<AccountModel>>,
        $FutureProvider<List<AccountModel>> {
  /// One account for each server of this device that does not answer, while the device does have a network. Asked again
  /// until they all do.
  UnreachableAccountsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'unreachableAccountsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$unreachableAccountsHash();

  @$internal
  @override
  $FutureProviderElement<List<AccountModel>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<AccountModel>> create(Ref ref) {
    return unreachableAccounts(ref);
  }
}

String _$unreachableAccountsHash() =>
    r'238f526f9c9000bdf7917edd7f2ccf2d5a679666';
