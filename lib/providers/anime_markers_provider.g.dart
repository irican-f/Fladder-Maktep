// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'anime_markers_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Moonbase markers of one series, kept for the session (one cheap call per series). No Moonbase, an error or a
/// series it does not know all give an empty map: no badge, no switch. Invalidated with the series page refresh.

@ProviderFor(animeMarkers)
final animeMarkersProvider = AnimeMarkersFamily._();

/// Moonbase markers of one series, kept for the session (one cheap call per series). No Moonbase, an error or a
/// series it does not know all give an empty map: no badge, no switch. Invalidated with the series page refresh.

final class AnimeMarkersProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, AnimeMarker>>,
          Map<String, AnimeMarker>,
          FutureOr<Map<String, AnimeMarker>>
        >
    with
        $FutureModifier<Map<String, AnimeMarker>>,
        $FutureProvider<Map<String, AnimeMarker>> {
  /// Moonbase markers of one series, kept for the session (one cheap call per series). No Moonbase, an error or a
  /// series it does not know all give an empty map: no badge, no switch. Invalidated with the series page refresh.
  AnimeMarkersProvider._({
    required AnimeMarkersFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'animeMarkersProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$animeMarkersHash();

  @override
  String toString() {
    return r'animeMarkersProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Map<String, AnimeMarker>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, AnimeMarker>> create(Ref ref) {
    final argument = this.argument as String;
    return animeMarkers(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AnimeMarkersProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$animeMarkersHash() => r'1c7f5830e1022cec654bba8e13c67ae9601c2ea4';

/// Moonbase markers of one series, kept for the session (one cheap call per series). No Moonbase, an error or a
/// series it does not know all give an empty map: no badge, no switch. Invalidated with the series page refresh.

final class AnimeMarkersFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Map<String, AnimeMarker>>, String> {
  AnimeMarkersFamily._()
    : super(
        retry: null,
        name: r'animeMarkersProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// Moonbase markers of one series, kept for the session (one cheap call per series). No Moonbase, an error or a
  /// series it does not know all give an empty map: no badge, no switch. Invalidated with the series page refresh.

  AnimeMarkersProvider call(String seriesId) =>
      AnimeMarkersProvider._(argument: seriesId, from: this);

  @override
  String toString() => r'animeMarkersProvider';
}

/// My masked series ids. Null (no plugin, or the server could not answer) hides the switch.

@ProviderFor(HiddenFillerSeries)
final hiddenFillerSeriesProvider = HiddenFillerSeriesProvider._();

/// My masked series ids. Null (no plugin, or the server could not answer) hides the switch.
final class HiddenFillerSeriesProvider
    extends $AsyncNotifierProvider<HiddenFillerSeries, Set<String>?> {
  /// My masked series ids. Null (no plugin, or the server could not answer) hides the switch.
  HiddenFillerSeriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hiddenFillerSeriesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hiddenFillerSeriesHash();

  @$internal
  @override
  HiddenFillerSeries create() => HiddenFillerSeries();
}

String _$hiddenFillerSeriesHash() =>
    r'8e827aa91ecd346bfea017d70ccd3cb52a8d107f';

/// My masked series ids. Null (no plugin, or the server could not answer) hides the switch.

abstract class _$HiddenFillerSeries extends $AsyncNotifier<Set<String>?> {
  FutureOr<Set<String>?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<Set<String>?>, Set<String>?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<Set<String>?>, Set<String>?>,
              AsyncValue<Set<String>?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Episode ids (marker keys) hidden in [seriesId]: empty unless the series is masked.

@ProviderFor(hiddenEpisodes)
final hiddenEpisodesProvider = HiddenEpisodesFamily._();

/// Episode ids (marker keys) hidden in [seriesId]: empty unless the series is masked.

final class HiddenEpisodesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Set<String>>,
          Set<String>,
          FutureOr<Set<String>>
        >
    with $FutureModifier<Set<String>>, $FutureProvider<Set<String>> {
  /// Episode ids (marker keys) hidden in [seriesId]: empty unless the series is masked.
  HiddenEpisodesProvider._({
    required HiddenEpisodesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hiddenEpisodesProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hiddenEpisodesHash();

  @override
  String toString() {
    return r'hiddenEpisodesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Set<String>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Set<String>> create(Ref ref) {
    final argument = this.argument as String;
    return hiddenEpisodes(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HiddenEpisodesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hiddenEpisodesHash() => r'7de938b7a6a4760fa5d4d41d4352b54e40ce7804';

/// Episode ids (marker keys) hidden in [seriesId]: empty unless the series is masked.

final class HiddenEpisodesFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Set<String>>, String> {
  HiddenEpisodesFamily._()
    : super(
        retry: null,
        name: r'hiddenEpisodesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// Episode ids (marker keys) hidden in [seriesId]: empty unless the series is masked.

  HiddenEpisodesProvider call(String seriesId) =>
      HiddenEpisodesProvider._(argument: seriesId, from: this);

  @override
  String toString() => r'hiddenEpisodesProvider';
}

/// Series whose hidden episodes the user revealed with "Afficher", for the session.

@ProviderFor(RevealedFillerSeries)
final revealedFillerSeriesProvider = RevealedFillerSeriesProvider._();

/// Series whose hidden episodes the user revealed with "Afficher", for the session.
final class RevealedFillerSeriesProvider
    extends $NotifierProvider<RevealedFillerSeries, Set<String>> {
  /// Series whose hidden episodes the user revealed with "Afficher", for the session.
  RevealedFillerSeriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'revealedFillerSeriesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$revealedFillerSeriesHash();

  @$internal
  @override
  RevealedFillerSeries create() => RevealedFillerSeries();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<String>>(value),
    );
  }
}

String _$revealedFillerSeriesHash() =>
    r'3d93e66e0f827c90376da3cd93ea56c0b3096e45';

/// Series whose hidden episodes the user revealed with "Afficher", for the session.

abstract class _$RevealedFillerSeries extends $Notifier<Set<String>> {
  Set<String> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Set<String>, Set<String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Set<String>, Set<String>>,
              Set<String>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
