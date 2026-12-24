// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'books_home_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The page Livres. Nothing is asked for before it opens, nor while it is not on screen.

@ProviderFor(BooksHome)
final booksHomeProvider = BooksHomeProvider._();

/// The page Livres. Nothing is asked for before it opens, nor while it is not on screen.
final class BooksHomeProvider extends $NotifierProvider<BooksHome, BooksHomeModel> {
  /// The page Livres. Nothing is asked for before it opens, nor while it is not on screen.
  BooksHomeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'booksHomeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$booksHomeHash();

  @$internal
  @override
  BooksHome create() => BooksHome();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BooksHomeModel value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<BooksHomeModel>(value));
  }
}

String _$booksHomeHash() => r'bbdaadd34bc841a3991cfc10725345d12a1f9530';

/// The page Livres. Nothing is asked for before it opens, nor while it is not on screen.

abstract class _$BooksHome extends $Notifier<BooksHomeModel> {
  BooksHomeModel build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BooksHomeModel, BooksHomeModel>;
    final element =
        ref.element
            as $ClassProviderElement<AnyNotifier<BooksHomeModel, BooksHomeModel>, BooksHomeModel, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
