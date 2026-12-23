// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recent_books_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What is new in the series of the "Ajoutés récemment" rows, by folder id.

@ProviderFor(NewBooksBySeries)
final newBooksBySeriesProvider = NewBooksBySeriesProvider._();

/// What is new in the series of the "Ajoutés récemment" rows, by folder id.
final class NewBooksBySeriesProvider
    extends $NotifierProvider<NewBooksBySeries, Map<String, NewBooks>> {
  /// What is new in the series of the "Ajoutés récemment" rows, by folder id.
  NewBooksBySeriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'newBooksBySeriesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$newBooksBySeriesHash();

  @$internal
  @override
  NewBooksBySeries create() => NewBooksBySeries();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, NewBooks> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, NewBooks>>(value),
    );
  }
}

String _$newBooksBySeriesHash() => r'9ecb8b9eb4286448cd2e63e759232e6bc60ce1a4';

/// What is new in the series of the "Ajoutés récemment" rows, by folder id.

abstract class _$NewBooksBySeries extends $Notifier<Map<String, NewBooks>> {
  Map<String, NewBooks> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Map<String, NewBooks>, Map<String, NewBooks>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Map<String, NewBooks>, Map<String, NewBooks>>,
              Map<String, NewBooks>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
