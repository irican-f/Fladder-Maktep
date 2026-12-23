// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'jellybot_add_flow_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Drives the add flow. State is null when no flow is active. The sheet (`AddFlowSheet`) is a thin consumer.
///
/// The entries:
/// - [startGroup] (Ajouter grid): summary confirm (with the season for a series) → preview → (duplicate) → commit.
/// - [startGroup] with a book: summary confirm → one add for every site, without preview.
/// - [start] (an admin's pick in "Autres versions"): extract → (season) → (duplicate) → confirm with the name
///   field → commit, as before.
///
/// keepAlive because the flow is started via `ref.read` before the sheet mounts — with autoDispose the provider
/// would be disposed in that listener gap. Lifecycle is managed manually: `showAddFlowSheet` calls `cancel()` when
/// the sheet closes.

@ProviderFor(JellybotAddFlow)
final jellybotAddFlowProvider = JellybotAddFlowProvider._();

/// Drives the add flow. State is null when no flow is active. The sheet (`AddFlowSheet`) is a thin consumer.
///
/// The entries:
/// - [startGroup] (Ajouter grid): summary confirm (with the season for a series) → preview → (duplicate) → commit.
/// - [startGroup] with a book: summary confirm → one add for every site, without preview.
/// - [start] (an admin's pick in "Autres versions"): extract → (season) → (duplicate) → confirm with the name
///   field → commit, as before.
///
/// keepAlive because the flow is started via `ref.read` before the sheet mounts — with autoDispose the provider
/// would be disposed in that listener gap. Lifecycle is managed manually: `showAddFlowSheet` calls `cancel()` when
/// the sheet closes.
final class JellybotAddFlowProvider
    extends $NotifierProvider<JellybotAddFlow, JellybotAddFlowState?> {
  /// Drives the add flow. State is null when no flow is active. The sheet (`AddFlowSheet`) is a thin consumer.
  ///
  /// The entries:
  /// - [startGroup] (Ajouter grid): summary confirm (with the season for a series) → preview → (duplicate) → commit.
  /// - [startGroup] with a book: summary confirm → one add for every site, without preview.
  /// - [start] (an admin's pick in "Autres versions"): extract → (season) → (duplicate) → confirm with the name
  ///   field → commit, as before.
  ///
  /// keepAlive because the flow is started via `ref.read` before the sheet mounts — with autoDispose the provider
  /// would be disposed in that listener gap. Lifecycle is managed manually: `showAddFlowSheet` calls `cancel()` when
  /// the sheet closes.
  JellybotAddFlowProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jellybotAddFlowProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotAddFlowHash();

  @$internal
  @override
  JellybotAddFlow create() => JellybotAddFlow();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(JellybotAddFlowState? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<JellybotAddFlowState?>(value),
    );
  }
}

String _$jellybotAddFlowHash() => r'3af0bc8b383384173b8b9fbf489e873be0521a32';

/// Drives the add flow. State is null when no flow is active. The sheet (`AddFlowSheet`) is a thin consumer.
///
/// The entries:
/// - [startGroup] (Ajouter grid): summary confirm (with the season for a series) → preview → (duplicate) → commit.
/// - [startGroup] with a book: summary confirm → one add for every site, without preview.
/// - [start] (an admin's pick in "Autres versions"): extract → (season) → (duplicate) → confirm with the name
///   field → commit, as before.
///
/// keepAlive because the flow is started via `ref.read` before the sheet mounts — with autoDispose the provider
/// would be disposed in that listener gap. Lifecycle is managed manually: `showAddFlowSheet` calls `cancel()` when
/// the sheet closes.

abstract class _$JellybotAddFlow extends $Notifier<JellybotAddFlowState?> {
  JellybotAddFlowState? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<JellybotAddFlowState?, JellybotAddFlowState?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<JellybotAddFlowState?, JellybotAddFlowState?>,
              JellybotAddFlowState?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Grouped search for the Ajouter tab: `POST /api/add/search`. Null (the empty state) for an empty query or
/// when no JellyBot is configured, so a retry that can never succeed is not offered.

@ProviderFor(jellybotAddSearch)
final jellybotAddSearchProvider = JellybotAddSearchFamily._();

/// Grouped search for the Ajouter tab: `POST /api/add/search`. Null (the empty state) for an empty query or
/// when no JellyBot is configured, so a retry that can never succeed is not offered.

final class JellybotAddSearchProvider
    extends
        $FunctionalProvider<
          AsyncValue<AddSearchResponseDto?>,
          AddSearchResponseDto?,
          FutureOr<AddSearchResponseDto?>
        >
    with
        $FutureModifier<AddSearchResponseDto?>,
        $FutureProvider<AddSearchResponseDto?> {
  /// Grouped search for the Ajouter tab: `POST /api/add/search`. Null (the empty state) for an empty query or
  /// when no JellyBot is configured, so a retry that can never succeed is not offered.
  JellybotAddSearchProvider._({
    required JellybotAddSearchFamily super.from,
    required (String, AddSearchTab) super.argument,
  }) : super(
         retry: null,
         name: r'jellybotAddSearchProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$jellybotAddSearchHash();

  @override
  String toString() {
    return r'jellybotAddSearchProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<AddSearchResponseDto?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AddSearchResponseDto?> create(Ref ref) {
    final argument = this.argument as (String, AddSearchTab);
    return jellybotAddSearch(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is JellybotAddSearchProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$jellybotAddSearchHash() => r'e4eb587c34d1d38172d48a626eda8e4aeea39d6d';

/// Grouped search for the Ajouter tab: `POST /api/add/search`. Null (the empty state) for an empty query or
/// when no JellyBot is configured, so a retry that can never succeed is not offered.

final class JellybotAddSearchFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<AddSearchResponseDto?>,
          (String, AddSearchTab)
        > {
  JellybotAddSearchFamily._()
    : super(
        retry: null,
        name: r'jellybotAddSearchProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Grouped search for the Ajouter tab: `POST /api/add/search`. Null (the empty state) for an empty query or
  /// when no JellyBot is configured, so a retry that can never succeed is not offered.

  JellybotAddSearchProvider call(String query, AddSearchTab tab) =>
      JellybotAddSearchProvider._(argument: (query, tab), from: this);

  @override
  String toString() => r'jellybotAddSearchProvider';
}
