// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_address_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(serverAddress)
final serverAddressProvider = ServerAddressProvider._();

final class ServerAddressProvider extends $FunctionalProvider<ServerAddress, ServerAddress, ServerAddress>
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
  $ProviderElement<ServerAddress> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ServerAddress create(Ref ref) {
    return serverAddress(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ServerAddress value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ServerAddress>(value));
  }
}

String _$serverAddressHash() => r'c446d888a3543863124283bb80927a145c8c0bd6';

/// One account for each server of this device that does not answer, while the device does have a network.

@ProviderFor(unreachableAccounts)
final unreachableAccountsProvider = UnreachableAccountsProvider._();

/// One account for each server of this device that does not answer, while the device does have a network.

final class UnreachableAccountsProvider
    extends $FunctionalProvider<AsyncValue<List<AccountModel>>, List<AccountModel>, FutureOr<List<AccountModel>>>
    with $FutureModifier<List<AccountModel>>, $FutureProvider<List<AccountModel>> {
  /// One account for each server of this device that does not answer, while the device does have a network.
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
  $FutureProviderElement<List<AccountModel>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<AccountModel>> create(Ref ref) {
    return unreachableAccounts(ref);
  }
}

String _$unreachableAccountsHash() => r'109498d3c22ed9405040655d23c9e70d21481c88';
