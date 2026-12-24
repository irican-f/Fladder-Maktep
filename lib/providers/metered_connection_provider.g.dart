// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'metered_connection_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the user is on mobile data. Asked of the device itself: the app's own connection state also says "mobile"
/// while it doesn't know.

@ProviderFor(MeteredConnection)
final meteredConnectionProvider = MeteredConnectionProvider._();

/// Whether the user is on mobile data. Asked of the device itself: the app's own connection state also says "mobile"
/// while it doesn't know.
final class MeteredConnectionProvider
    extends $NotifierProvider<MeteredConnection, bool> {
  /// Whether the user is on mobile data. Asked of the device itself: the app's own connection state also says "mobile"
  /// while it doesn't know.
  MeteredConnectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'meteredConnectionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$meteredConnectionHash();

  @$internal
  @override
  MeteredConnection create() => MeteredConnection();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$meteredConnectionHash() => r'ce02901c3547c77216ad950a0add2d829545ad44';

/// Whether the user is on mobile data. Asked of the device itself: the app's own connection state also says "mobile"
/// while it doesn't know.

abstract class _$MeteredConnection extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
