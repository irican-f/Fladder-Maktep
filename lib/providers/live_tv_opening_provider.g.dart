// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'live_tv_opening_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Opens channels: asks JellyBot for the link, then plays it. The state is the id of the channel being opened. Only the
/// last one chosen plays, however late the answers come.

@ProviderFor(LiveTvOpening)
final liveTvOpeningProvider = LiveTvOpeningProvider._();

/// Opens channels: asks JellyBot for the link, then plays it. The state is the id of the channel being opened. Only the
/// last one chosen plays, however late the answers come.
final class LiveTvOpeningProvider extends $NotifierProvider<LiveTvOpening, String?> {
  /// Opens channels: asks JellyBot for the link, then plays it. The state is the id of the channel being opened. Only the
  /// last one chosen plays, however late the answers come.
  LiveTvOpeningProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'liveTvOpeningProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$liveTvOpeningHash();

  @$internal
  @override
  LiveTvOpening create() => LiveTvOpening();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<String?>(value));
  }
}

String _$liveTvOpeningHash() => r'f8f698e02776b22687a90b6ecca0e9f9367c0e58';

/// Opens channels: asks JellyBot for the link, then plays it. The state is the id of the channel being opened. Only the
/// last one chosen plays, however late the answers come.

abstract class _$LiveTvOpening extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<String?, String?>, String?, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
