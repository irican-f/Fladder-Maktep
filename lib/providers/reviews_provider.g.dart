// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reviews_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(reviewsClient)
final reviewsClientProvider = ReviewsClientProvider._();

final class ReviewsClientProvider
    extends $FunctionalProvider<ReviewsClient, ReviewsClient, ReviewsClient>
    with $Provider<ReviewsClient> {
  ReviewsClientProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reviewsClientProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reviewsClientHash();

  @$internal
  @override
  $ProviderElement<ReviewsClient> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ReviewsClient create(Ref ref) {
    return reviewsClient(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReviewsClient value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReviewsClient>(value),
    );
  }
}

String _$reviewsClientHash() => r'ae1726d82d5122500ad4edf8e574402c33b451ff';

/// My scores by item id, in the plugin's order (score, then title). Asked once per session and user: it is also
/// the plugin check, so null (no plugin, or the server could not answer) hides every review control.
/// Refreshed after each save or delete with `ref.invalidate(myScoresProvider)`; the old map stays while it loads.

@ProviderFor(myScores)
final myScoresProvider = MyScoresProvider._();

/// My scores by item id, in the plugin's order (score, then title). Asked once per session and user: it is also
/// the plugin check, so null (no plugin, or the server could not answer) hides every review control.
/// Refreshed after each save or delete with `ref.invalidate(myScoresProvider)`; the old map stays while it loads.

final class MyScoresProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, int>?>,
          Map<String, int>?,
          FutureOr<Map<String, int>?>
        >
    with
        $FutureModifier<Map<String, int>?>,
        $FutureProvider<Map<String, int>?> {
  /// My scores by item id, in the plugin's order (score, then title). Asked once per session and user: it is also
  /// the plugin check, so null (no plugin, or the server could not answer) hides every review control.
  /// Refreshed after each save or delete with `ref.invalidate(myScoresProvider)`; the old map stays while it loads.
  MyScoresProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'myScoresProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$myScoresHash();

  @$internal
  @override
  $FutureProviderElement<Map<String, int>?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, int>?> create(Ref ref) {
    return myScores(ref);
  }
}

String _$myScoresHash() => r'479852dc3862537b31383f170d471dcf4c5dee21';

/// My review of one title, for the details sheet.

@ProviderFor(myReview)
final myReviewProvider = MyReviewFamily._();

/// My review of one title, for the details sheet.

final class MyReviewProvider
    extends $FunctionalProvider<AsyncValue<Review?>, Review?, FutureOr<Review?>>
    with $FutureModifier<Review?>, $FutureProvider<Review?> {
  /// My review of one title, for the details sheet.
  MyReviewProvider._({
    required MyReviewFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'myReviewProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$myReviewHash();

  @override
  String toString() {
    return r'myReviewProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Review?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Review?> create(Ref ref) {
    final argument = this.argument as String;
    return myReview(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is MyReviewProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$myReviewHash() => r'3664fd9fe9e3d00dd7c6c9e2c3e3514b7f3c7a90';

/// My review of one title, for the details sheet.

final class MyReviewFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Review?>, String> {
  MyReviewFamily._()
    : super(
        retry: null,
        name: r'myReviewProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// My review of one title, for the details sheet.

  MyReviewProvider call(String itemId) =>
      MyReviewProvider._(argument: itemId, from: this);

  @override
  String toString() => r'myReviewProvider';
}

/// The plugin's `/JellyMaktep/Items` as a [JellyService]: Jellyfin's `/Items` query, parameters and parsing, plus
/// `reviewFilter` ([rated] true: rated only, false: not rated only) and, with [byScore], `sortBy=MyScore` (rated by
/// score, then unrated by name). Paged and sorted server-side.

@ProviderFor(reviewItemsService)
final reviewItemsServiceProvider = ReviewItemsServiceFamily._();

/// The plugin's `/JellyMaktep/Items` as a [JellyService]: Jellyfin's `/Items` query, parameters and parsing, plus
/// `reviewFilter` ([rated] true: rated only, false: not rated only) and, with [byScore], `sortBy=MyScore` (rated by
/// score, then unrated by name). Paged and sorted server-side.

final class ReviewItemsServiceProvider
    extends $FunctionalProvider<JellyService, JellyService, JellyService>
    with $Provider<JellyService> {
  /// The plugin's `/JellyMaktep/Items` as a [JellyService]: Jellyfin's `/Items` query, parameters and parsing, plus
  /// `reviewFilter` ([rated] true: rated only, false: not rated only) and, with [byScore], `sortBy=MyScore` (rated by
  /// score, then unrated by name). Paged and sorted server-side.
  ReviewItemsServiceProvider._({
    required ReviewItemsServiceFamily super.from,
    required (bool?, bool) super.argument,
  }) : super(
         retry: null,
         name: r'reviewItemsServiceProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$reviewItemsServiceHash();

  @override
  String toString() {
    return r'reviewItemsServiceProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<JellyService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  JellyService create(Ref ref) {
    final argument = this.argument as (bool?, bool);
    return reviewItemsService(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(JellyService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<JellyService>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ReviewItemsServiceProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$reviewItemsServiceHash() =>
    r'237426998cf4f133485cbaf971fa916059097ee1';

/// The plugin's `/JellyMaktep/Items` as a [JellyService]: Jellyfin's `/Items` query, parameters and parsing, plus
/// `reviewFilter` ([rated] true: rated only, false: not rated only) and, with [byScore], `sortBy=MyScore` (rated by
/// score, then unrated by name). Paged and sorted server-side.

final class ReviewItemsServiceFamily extends $Family
    with $FunctionalFamilyOverride<JellyService, (bool?, bool)> {
  ReviewItemsServiceFamily._()
    : super(
        retry: null,
        name: r'reviewItemsServiceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// The plugin's `/JellyMaktep/Items` as a [JellyService]: Jellyfin's `/Items` query, parameters and parsing, plus
  /// `reviewFilter` ([rated] true: rated only, false: not rated only) and, with [byScore], `sortBy=MyScore` (rated by
  /// score, then unrated by name). Paged and sorted server-side.

  ReviewItemsServiceProvider call(bool? rated, bool byScore) =>
      ReviewItemsServiceProvider._(argument: (rated, byScore), from: this);

  @override
  String toString() => r'reviewItemsServiceProvider';
}

/// "Mes critiques": my reviews with their titles, in the plugin's order. Titles that Jellyfin no longer returns
/// are left out.

@ProviderFor(myReviewList)
final myReviewListProvider = MyReviewListFamily._();

/// "Mes critiques": my reviews with their titles, in the plugin's order. Titles that Jellyfin no longer returns
/// are left out.

final class MyReviewListProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<({ItemBaseModel item, Review review})>>,
          List<({ItemBaseModel item, Review review})>,
          FutureOr<List<({ItemBaseModel item, Review review})>>
        >
    with
        $FutureModifier<List<({ItemBaseModel item, Review review})>>,
        $FutureProvider<List<({ItemBaseModel item, Review review})>> {
  /// "Mes critiques": my reviews with their titles, in the plugin's order. Titles that Jellyfin no longer returns
  /// are left out.
  MyReviewListProvider._({
    required MyReviewListFamily super.from,
    required ReviewOrder super.argument,
  }) : super(
         retry: null,
         name: r'myReviewListProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$myReviewListHash();

  @override
  String toString() {
    return r'myReviewListProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<({ItemBaseModel item, Review review})>>
  $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<({ItemBaseModel item, Review review})>> create(Ref ref) {
    final argument = this.argument as ReviewOrder;
    return myReviewList(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is MyReviewListProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$myReviewListHash() => r'8e3d3ca42c31261cc85e0d6a6eec3f01a0c163ae';

/// "Mes critiques": my reviews with their titles, in the plugin's order. Titles that Jellyfin no longer returns
/// are left out.

final class MyReviewListFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<({ItemBaseModel item, Review review})>>,
          ReviewOrder
        > {
  MyReviewListFamily._()
    : super(
        retry: null,
        name: r'myReviewListProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// "Mes critiques": my reviews with their titles, in the plugin's order. Titles that Jellyfin no longer returns
  /// are left out.

  MyReviewListProvider call(ReviewOrder order) =>
      MyReviewListProvider._(argument: order, from: this);

  @override
  String toString() => r'myReviewListProvider';
}
