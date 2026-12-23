// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'jellybot_books_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether JellyBot can add books. It has no version to read, so this sends an add with no release: a JellyBot that
/// knows books refuses it with 400 before doing anything, an older one has no such route (404 or 405). Any other
/// answer, or none, is an error that counts as no until [retryKnowsBooks]. Asked again whenever the access check is.

@ProviderFor(jellybotKnowsBooks)
final jellybotKnowsBooksProvider = JellybotKnowsBooksProvider._();

/// Whether JellyBot can add books. It has no version to read, so this sends an add with no release: a JellyBot that
/// knows books refuses it with 400 before doing anything, an older one has no such route (404 or 405). Any other
/// answer, or none, is an error that counts as no until [retryKnowsBooks]. Asked again whenever the access check is.

final class JellybotKnowsBooksProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  /// Whether JellyBot can add books. It has no version to read, so this sends an add with no release: a JellyBot that
  /// knows books refuses it with 400 before doing anything, an older one has no such route (404 or 405). Any other
  /// answer, or none, is an error that counts as no until [retryKnowsBooks]. Asked again whenever the access check is.
  JellybotKnowsBooksProvider._()
    : super(
        from: null,
        argument: null,
        retry: _noRetry,
        name: r'jellybotKnowsBooksProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotKnowsBooksHash();

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    return jellybotKnowsBooks(ref);
  }
}

String _$jellybotKnowsBooksHash() =>
    r'32aa278dc629a3d441ec70629de63a22a4902dbb';

/// Following a book series (`POST /api/add/book`) and, for admins, stopping it on one site.

@ProviderFor(JellybotBookActions)
final jellybotBookActionsProvider = JellybotBookActionsProvider._();

/// Following a book series (`POST /api/add/book`) and, for admins, stopping it on one site.
final class JellybotBookActionsProvider
    extends $NotifierProvider<JellybotBookActions, void> {
  /// Following a book series (`POST /api/add/book`) and, for admins, stopping it on one site.
  JellybotBookActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jellybotBookActionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotBookActionsHash();

  @$internal
  @override
  JellybotBookActions create() => JellybotBookActions();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$jellybotBookActionsHash() =>
    r'392941d245146040c18ead7fe5716a36cfc1d1e0';

/// Following a book series (`POST /api/add/book`) and, for admins, stopping it on one site.

abstract class _$JellybotBookActions extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
