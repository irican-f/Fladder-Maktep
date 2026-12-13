// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'jellybot_additions_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Mes ajouts (`GET /api/me/additions`): the user's additions, or everyone's with [all]. Empty when JellyBot is not
/// configured; throws [JellybotAdditionsException] when JellyBot does not answer.

@ProviderFor(jellybotAdditions)
final jellybotAdditionsProvider = JellybotAdditionsFamily._();

/// Mes ajouts (`GET /api/me/additions`): the user's additions, or everyone's with [all]. Empty when JellyBot is not
/// configured; throws [JellybotAdditionsException] when JellyBot does not answer.

final class JellybotAdditionsProvider
    extends $FunctionalProvider<AsyncValue<List<AdditionDto>>, List<AdditionDto>, FutureOr<List<AdditionDto>>>
    with $FutureModifier<List<AdditionDto>>, $FutureProvider<List<AdditionDto>> {
  /// Mes ajouts (`GET /api/me/additions`): the user's additions, or everyone's with [all]. Empty when JellyBot is not
  /// configured; throws [JellybotAdditionsException] when JellyBot does not answer.
  JellybotAdditionsProvider._({required JellybotAdditionsFamily super.from, required bool super.argument})
    : super(
        retry: null,
        name: r'jellybotAdditionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotAdditionsHash();

  @override
  String toString() {
    return r'jellybotAdditionsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<AdditionDto>> $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<AdditionDto>> create(Ref ref) {
    final argument = this.argument as bool;
    return jellybotAdditions(ref, all: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is JellybotAdditionsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$jellybotAdditionsHash() => r'5d23d98e7ef7b9b004d1be53b3c704e142f6c28a';

/// Mes ajouts (`GET /api/me/additions`): the user's additions, or everyone's with [all]. Empty when JellyBot is not
/// configured; throws [JellybotAdditionsException] when JellyBot does not answer.

final class JellybotAdditionsFamily extends $Family with $FunctionalFamilyOverride<FutureOr<List<AdditionDto>>, bool> {
  JellybotAdditionsFamily._()
    : super(
        retry: null,
        name: r'jellybotAdditionsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Mes ajouts (`GET /api/me/additions`): the user's additions, or everyone's with [all]. Empty when JellyBot is not
  /// configured; throws [JellybotAdditionsException] when JellyBot does not answer.

  JellybotAdditionsProvider call({bool all = false}) => JellybotAdditionsProvider._(argument: all, from: this);

  @override
  String toString() => r'jellybotAdditionsProvider';
}

/// The Mes ajouts tab badge: the user's additions not yet ready (series rule in [countsInMyAddsBadge]).

@ProviderFor(jellybotMyAddsBadge)
final jellybotMyAddsBadgeProvider = JellybotMyAddsBadgeProvider._();

/// The Mes ajouts tab badge: the user's additions not yet ready (series rule in [countsInMyAddsBadge]).

final class JellybotMyAddsBadgeProvider extends $FunctionalProvider<int, int, int> with $Provider<int> {
  /// The Mes ajouts tab badge: the user's additions not yet ready (series rule in [countsInMyAddsBadge]).
  JellybotMyAddsBadgeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jellybotMyAddsBadgeProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotMyAddsBadgeHash();

  @$internal
  @override
  $ProviderElement<int> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  int create(Ref ref) {
    return jellybotMyAddsBadge(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<int>(value));
  }
}

String _$jellybotMyAddsBadgeHash() => r'c757c960baed98e60f995ec7689fc1f61e03ec65';

/// The Accueil row "En cours d'ajout": empty while loading or when JellyBot is unreachable, so it never holds the
/// home page back.

@ProviderFor(jellybotHomeAdditions)
final jellybotHomeAdditionsProvider = JellybotHomeAdditionsProvider._();

/// The Accueil row "En cours d'ajout": empty while loading or when JellyBot is unreachable, so it never holds the
/// home page back.

final class JellybotHomeAdditionsProvider
    extends $FunctionalProvider<List<AdditionDto>, List<AdditionDto>, List<AdditionDto>>
    with $Provider<List<AdditionDto>> {
  /// The Accueil row "En cours d'ajout": empty while loading or when JellyBot is unreachable, so it never holds the
  /// home page back.
  JellybotHomeAdditionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jellybotHomeAdditionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotHomeAdditionsHash();

  @$internal
  @override
  $ProviderElement<List<AdditionDto>> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  List<AdditionDto> create(Ref ref) {
    return jellybotHomeAdditions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<AdditionDto> value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<List<AdditionDto>>(value));
  }
}

String _$jellybotHomeAdditionsHash() => r'f741873344aaafe198a8fd21af797c43d77f241f';

/// "Tous les ajouts" switch, off by default.

@ProviderFor(JellybotMyAddsShowAll)
final jellybotMyAddsShowAllProvider = JellybotMyAddsShowAllProvider._();

/// "Tous les ajouts" switch, off by default.
final class JellybotMyAddsShowAllProvider extends $NotifierProvider<JellybotMyAddsShowAll, bool> {
  /// "Tous les ajouts" switch, off by default.
  JellybotMyAddsShowAllProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jellybotMyAddsShowAllProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotMyAddsShowAllHash();

  @$internal
  @override
  JellybotMyAddsShowAll create() => JellybotMyAddsShowAll();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<bool>(value));
  }
}

String _$jellybotMyAddsShowAllHash() => r'5c781c9a38bf406717a9fc2c34c9bb9bedf0aafc';

/// "Tous les ajouts" switch, off by default.

abstract class _$JellybotMyAddsShowAll extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<bool, bool>, bool, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}

/// Retirer (`DELETE /api/me/additions/{id}`) and, for admins, Réessayer (un-parks the link with the existing admin
/// update). Both refresh the list; both return whether JellyBot accepted.

@ProviderFor(JellybotAdditionActions)
final jellybotAdditionActionsProvider = JellybotAdditionActionsProvider._();

/// Retirer (`DELETE /api/me/additions/{id}`) and, for admins, Réessayer (un-parks the link with the existing admin
/// update). Both refresh the list; both return whether JellyBot accepted.
final class JellybotAdditionActionsProvider extends $NotifierProvider<JellybotAdditionActions, void> {
  /// Retirer (`DELETE /api/me/additions/{id}`) and, for admins, Réessayer (un-parks the link with the existing admin
  /// update). Both refresh the list; both return whether JellyBot accepted.
  JellybotAdditionActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jellybotAdditionActionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotAdditionActionsHash();

  @$internal
  @override
  JellybotAdditionActions create() => JellybotAdditionActions();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<void>(value));
  }
}

String _$jellybotAdditionActionsHash() => r'0dcf5009fc85a0582301efc9ff8702533e5dbf8c';

/// Retirer (`DELETE /api/me/additions/{id}`) and, for admins, Réessayer (un-parks the link with the existing admin
/// update). Both refresh the list; both return whether JellyBot accepted.

abstract class _$JellybotAdditionActions extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<void, void>, void, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
