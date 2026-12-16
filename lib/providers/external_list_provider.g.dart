// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'external_list_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Moonbase's `/Moonfin/Ping`: which list sources the server has a key for, or null without Moonbase. Asked once per
/// session and user; it hides the external rows' catalogue.
// ponytail: raw requests on the Jellyfin ChopperClient, like moonbase_ratings_provider.dart.

@ProviderFor(moonbaseSources)
final moonbaseSourcesProvider = MoonbaseSourcesProvider._();

/// Moonbase's `/Moonfin/Ping`: which list sources the server has a key for, or null without Moonbase. Asked once per
/// session and user; it hides the external rows' catalogue.
// ponytail: raw requests on the Jellyfin ChopperClient, like moonbase_ratings_provider.dart.

final class MoonbaseSourcesProvider
    extends
        $FunctionalProvider<
          AsyncValue<({bool mdblist, bool tmdb})?>,
          ({bool mdblist, bool tmdb})?,
          FutureOr<({bool mdblist, bool tmdb})?>
        >
    with
        $FutureModifier<({bool mdblist, bool tmdb})?>,
        $FutureProvider<({bool mdblist, bool tmdb})?> {
  /// Moonbase's `/Moonfin/Ping`: which list sources the server has a key for, or null without Moonbase. Asked once per
  /// session and user; it hides the external rows' catalogue.
  // ponytail: raw requests on the Jellyfin ChopperClient, like moonbase_ratings_provider.dart.
  MoonbaseSourcesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'moonbaseSourcesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$moonbaseSourcesHash();

  @$internal
  @override
  $FutureProviderElement<({bool mdblist, bool tmdb})?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<({bool mdblist, bool tmdb})?> create(Ref ref) {
    return moonbaseSources(ref);
  }
}

String _$moonbaseSourcesHash() => r'c967c1bfea8324c95229d849d51727d288072f84';

/// The whole list in list order, each title with its Jellyfin item: one Moonbase call (cached 24 h there), then one
/// `POST /JellyMaktep/Library/Lookup` for every title. Without the lookup plugin every title shows absent. Throws when
/// Moonbase cannot give the list, so the row hides.

@ProviderFor(externalList)
final externalListProvider = ExternalListFamily._();

/// The whole list in list order, each title with its Jellyfin item: one Moonbase call (cached 24 h there), then one
/// `POST /JellyMaktep/Library/Lookup` for every title. Without the lookup plugin every title shows absent. Throws when
/// Moonbase cannot give the list, so the row hides.

final class ExternalListProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<ExternalEntry>>,
          List<ExternalEntry>,
          FutureOr<List<ExternalEntry>>
        >
    with
        $FutureModifier<List<ExternalEntry>>,
        $FutureProvider<List<ExternalEntry>> {
  /// The whole list in list order, each title with its Jellyfin item: one Moonbase call (cached 24 h there), then one
  /// `POST /JellyMaktep/Library/Lookup` for every title. Without the lookup plugin every title shows absent. Throws when
  /// Moonbase cannot give the list, so the row hides.
  ExternalListProvider._({
    required ExternalListFamily super.from,
    required DashboardSorting super.argument,
  }) : super(
         retry: null,
         name: r'externalListProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$externalListHash();

  @override
  String toString() {
    return r'externalListProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<ExternalEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<ExternalEntry>> create(Ref ref) {
    final argument = this.argument as DashboardSorting;
    return externalList(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ExternalListProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$externalListHash() => r'7d595f21e43704c569f9c79f681bceed25589c1b';

/// The whole list in list order, each title with its Jellyfin item: one Moonbase call (cached 24 h there), then one
/// `POST /JellyMaktep/Library/Lookup` for every title. Without the lookup plugin every title shows absent. Throws when
/// Moonbase cannot give the list, so the row hides.

final class ExternalListFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<ExternalEntry>>,
          DashboardSorting
        > {
  ExternalListFamily._()
    : super(
        retry: null,
        name: r'externalListProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// The whole list in list order, each title with its Jellyfin item: one Moonbase call (cached 24 h there), then one
  /// `POST /JellyMaktep/Library/Lookup` for every title. Without the lookup plugin every title shows absent. Throws when
  /// Moonbase cannot give the list, so the row hides.

  ExternalListProvider call(DashboardSorting section) =>
      ExternalListProvider._(argument: section, from: this);

  @override
  String toString() => r'externalListProvider';
}
