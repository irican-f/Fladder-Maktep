// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'connectivity_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The device has a network but the server does not answer: its address may have changed.

@ProviderFor(ServerUnreachable)
final serverUnreachableProvider = ServerUnreachableProvider._();

/// The device has a network but the server does not answer: its address may have changed.
final class ServerUnreachableProvider extends $NotifierProvider<ServerUnreachable, bool> {
  /// The device has a network but the server does not answer: its address may have changed.
  ServerUnreachableProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'serverUnreachableProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$serverUnreachableHash();

  @$internal
  @override
  ServerUnreachable create() => ServerUnreachable();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<bool>(value));
  }
}

String _$serverUnreachableHash() => r'ebea40f9ac342b11a0037ab89702a0cdea8bed06';

/// The device has a network but the server does not answer: its address may have changed.

abstract class _$ServerUnreachable extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<bool, bool>, bool, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(ConnectivityStatus)
final connectivityStatusProvider = ConnectivityStatusProvider._();

final class ConnectivityStatusProvider extends $NotifierProvider<ConnectivityStatus, ConnectionState> {
  ConnectivityStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'connectivityStatusProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$connectivityStatusHash();

  @$internal
  @override
  ConnectivityStatus create() => ConnectivityStatus();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConnectionState value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<ConnectionState>(value));
  }
}

String _$connectivityStatusHash() => r'3222aa6de4c03ac9bfbc98e57ad360658bdb07a1';

abstract class _$ConnectivityStatus extends $Notifier<ConnectionState> {
  ConnectionState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ConnectionState, ConnectionState>;
    final element =
        ref.element
            as $ClassProviderElement<AnyNotifier<ConnectionState, ConnectionState>, ConnectionState, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
