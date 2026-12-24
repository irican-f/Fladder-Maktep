// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'jellybot_access_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the current user can add titles with JellyBot (`GET /api/me/access`); false when JellyBot is not
/// configured. When JellyBot can't say (unreachable, or older than this endpoint) adding stays offered: the server
/// refuses it anyway. Refreshed with the dashboard.

@ProviderFor(jellybotCanAdd)
final jellybotCanAddProvider = JellybotCanAddProvider._();

/// Whether the current user can add titles with JellyBot (`GET /api/me/access`); false when JellyBot is not
/// configured. When JellyBot can't say (unreachable, or older than this endpoint) adding stays offered: the server
/// refuses it anyway. Refreshed with the dashboard.

final class JellybotCanAddProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  /// Whether the current user can add titles with JellyBot (`GET /api/me/access`); false when JellyBot is not
  /// configured. When JellyBot can't say (unreachable, or older than this endpoint) adding stays offered: the server
  /// refuses it anyway. Refreshed with the dashboard.
  JellybotCanAddProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jellybotCanAddProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotCanAddHash();

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    return jellybotCanAdd(ref);
  }
}

String _$jellybotCanAddHash() => r'12f7517b58b736147057eb0ba6bc50cc7f4341e3';
