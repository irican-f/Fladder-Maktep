// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_return_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// While the server is lost, and only then, asks for it again until it answers: with no rows on the Accueil nothing
/// else would. Never in the background. Without a network the server is not counted as lost.

@ProviderFor(serverReturn)
final serverReturnProvider = ServerReturnProvider._();

/// While the server is lost, and only then, asks for it again until it answers: with no rows on the Accueil nothing
/// else would. Never in the background. Without a network the server is not counted as lost.

final class ServerReturnProvider extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// While the server is lost, and only then, asks for it again until it answers: with no rows on the Accueil nothing
  /// else would. Never in the background. Without a network the server is not counted as lost.
  ServerReturnProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'serverReturnProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$serverReturnHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return serverReturn(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$serverReturnHash() => r'5bbd7e8a7462bc720838c2fef391b95d3a3b3028';
