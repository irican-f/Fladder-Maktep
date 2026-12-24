// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'offline_episodes_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Offline, the ids of the episodes of [seriesId] that can be played: those on the device. Null while online.

@ProviderFor(offlineEpisodes)
final offlineEpisodesProvider = OfflineEpisodesFamily._();

/// Offline, the ids of the episodes of [seriesId] that can be played: those on the device. Null while online.

final class OfflineEpisodesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Set<String>?>,
          Set<String>?,
          FutureOr<Set<String>?>
        >
    with $FutureModifier<Set<String>?>, $FutureProvider<Set<String>?> {
  /// Offline, the ids of the episodes of [seriesId] that can be played: those on the device. Null while online.
  OfflineEpisodesProvider._({
    required OfflineEpisodesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'offlineEpisodesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$offlineEpisodesHash();

  @override
  String toString() {
    return r'offlineEpisodesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Set<String>?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Set<String>?> create(Ref ref) {
    final argument = this.argument as String;
    return offlineEpisodes(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OfflineEpisodesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$offlineEpisodesHash() => r'6135d01f3d987c3bbde778d76974d74eced90677';

/// Offline, the ids of the episodes of [seriesId] that can be played: those on the device. Null while online.

final class OfflineEpisodesFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Set<String>?>, String> {
  OfflineEpisodesFamily._()
    : super(
        retry: null,
        name: r'offlineEpisodesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Offline, the ids of the episodes of [seriesId] that can be played: those on the device. Null while online.

  OfflineEpisodesProvider call(String seriesId) =>
      OfflineEpisodesProvider._(argument: seriesId, from: this);

  @override
  String toString() => r'offlineEpisodesProvider';
}
