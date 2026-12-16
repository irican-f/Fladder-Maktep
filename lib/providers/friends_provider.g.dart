// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'friends_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(friendsClient)
final friendsClientProvider = FriendsClientProvider._();

final class FriendsClientProvider
    extends $FunctionalProvider<FriendsClient, FriendsClient, FriendsClient>
    with $Provider<FriendsClient> {
  FriendsClientProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'friendsClientProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$friendsClientHash();

  @$internal
  @override
  $ProviderElement<FriendsClient> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FriendsClient create(Ref ref) {
    return friendsClient(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FriendsClient value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FriendsClient>(value),
    );
  }
}

String _$friendsClientHash() => r'd21071c8d50fa36b3abe29c70450a33642ab03b9';

/// My friends and requests. It is also the plugin check: null (no plugin, or the server could not answer) hides the
/// Amis entry and the profile. Refreshed after each action with `ref.invalidate(friendsOverviewProvider)`.

@ProviderFor(friendsOverview)
final friendsOverviewProvider = FriendsOverviewProvider._();

/// My friends and requests. It is also the plugin check: null (no plugin, or the server could not answer) hides the
/// Amis entry and the profile. Refreshed after each action with `ref.invalidate(friendsOverviewProvider)`.

final class FriendsOverviewProvider
    extends
        $FunctionalProvider<
          AsyncValue<FriendsOverview?>,
          FriendsOverview?,
          FutureOr<FriendsOverview?>
        >
    with $FutureModifier<FriendsOverview?>, $FutureProvider<FriendsOverview?> {
  /// My friends and requests. It is also the plugin check: null (no plugin, or the server could not answer) hides the
  /// Amis entry and the profile. Refreshed after each action with `ref.invalidate(friendsOverviewProvider)`.
  FriendsOverviewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'friendsOverviewProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$friendsOverviewHash();

  @$internal
  @override
  $FutureProviderElement<FriendsOverview?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<FriendsOverview?> create(Ref ref) {
    return friendsOverview(ref);
  }
}

String _$friendsOverviewHash() => r'c0f3619b5f22ee19f5355b0025f9686ef1d335b9';

@ProviderFor(friendSearch)
final friendSearchProvider = FriendSearchFamily._();

final class FriendSearchProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<FriendUser>>,
          List<FriendUser>,
          FutureOr<List<FriendUser>>
        >
    with $FutureModifier<List<FriendUser>>, $FutureProvider<List<FriendUser>> {
  FriendSearchProvider._({
    required FriendSearchFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'friendSearchProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$friendSearchHash();

  @override
  String toString() {
    return r'friendSearchProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<FriendUser>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<FriendUser>> create(Ref ref) {
    final argument = this.argument as String;
    return friendSearch(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is FriendSearchProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$friendSearchHash() => r'c816c36044f0168c2e71e4fe529377d33036f9df';

final class FriendSearchFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<FriendUser>>, String> {
  FriendSearchFamily._()
    : super(
        retry: null,
        name: r'friendSearchProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  FriendSearchProvider call(String name) =>
      FriendSearchProvider._(argument: name, from: this);

  @override
  String toString() => r'friendSearchProvider';
}

@ProviderFor(friendProfile)
final friendProfileProvider = FriendProfileFamily._();

final class FriendProfileProvider
    extends
        $FunctionalProvider<
          AsyncValue<FriendUser>,
          FriendUser,
          FutureOr<FriendUser>
        >
    with $FutureModifier<FriendUser>, $FutureProvider<FriendUser> {
  FriendProfileProvider._({
    required FriendProfileFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'friendProfileProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$friendProfileHash();

  @override
  String toString() {
    return r'friendProfileProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<FriendUser> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<FriendUser> create(Ref ref) {
    final argument = this.argument as String;
    return friendProfile(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is FriendProfileProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$friendProfileHash() => r'73ac77b582ba3a1eddec9be799870c8ffd8f0a2c';

final class FriendProfileFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<FriendUser>, String> {
  FriendProfileFamily._()
    : super(
        retry: null,
        name: r'friendProfileProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  FriendProfileProvider call(String userId) =>
      FriendProfileProvider._(argument: userId, from: this);

  @override
  String toString() => r'friendProfileProvider';
}

/// The plugin's `/JellyMaktep/Items` with `reviewsOf=[userId]` and `sortBy=[sort]`: the titles that user rated, as
/// items from my access and played state, filtered (types, genres, IsUnplayed) and paged by the plugin.

@ProviderFor(friendRatingsService)
final friendRatingsServiceProvider = FriendRatingsServiceFamily._();

/// The plugin's `/JellyMaktep/Items` with `reviewsOf=[userId]` and `sortBy=[sort]`: the titles that user rated, as
/// items from my access and played state, filtered (types, genres, IsUnplayed) and paged by the plugin.

final class FriendRatingsServiceProvider
    extends $FunctionalProvider<JellyService, JellyService, JellyService>
    with $Provider<JellyService> {
  /// The plugin's `/JellyMaktep/Items` with `reviewsOf=[userId]` and `sortBy=[sort]`: the titles that user rated, as
  /// items from my access and played state, filtered (types, genres, IsUnplayed) and paged by the plugin.
  FriendRatingsServiceProvider._({
    required FriendRatingsServiceFamily super.from,
    required (String, RatingsSort) super.argument,
  }) : super(
         retry: null,
         name: r'friendRatingsServiceProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$friendRatingsServiceHash();

  @override
  String toString() {
    return r'friendRatingsServiceProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<JellyService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  JellyService create(Ref ref) {
    final argument = this.argument as (String, RatingsSort);
    return friendRatingsService(ref, argument.$1, argument.$2);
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
    return other is FriendRatingsServiceProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$friendRatingsServiceHash() =>
    r'c5e355ebdeb4e948427092c110c5191ba19ad8bb';

/// The plugin's `/JellyMaktep/Items` with `reviewsOf=[userId]` and `sortBy=[sort]`: the titles that user rated, as
/// items from my access and played state, filtered (types, genres, IsUnplayed) and paged by the plugin.

final class FriendRatingsServiceFamily extends $Family
    with $FunctionalFamilyOverride<JellyService, (String, RatingsSort)> {
  FriendRatingsServiceFamily._()
    : super(
        retry: null,
        name: r'friendRatingsServiceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The plugin's `/JellyMaktep/Items` with `reviewsOf=[userId]` and `sortBy=[sort]`: the titles that user rated, as
  /// items from my access and played state, filtered (types, genres, IsUnplayed) and paged by the plugin.

  FriendRatingsServiceProvider call(String userId, RatingsSort sort) =>
      FriendRatingsServiceProvider._(argument: (userId, sort), from: this);

  @override
  String toString() => r'friendRatingsServiceProvider';
}

/// The server's movie and series genres, for the profile's genre filter.

@ProviderFor(ratingGenres)
final ratingGenresProvider = RatingGenresProvider._();

/// The server's movie and series genres, for the profile's genre filter.

final class RatingGenresProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<String>>,
          List<String>,
          FutureOr<List<String>>
        >
    with $FutureModifier<List<String>>, $FutureProvider<List<String>> {
  /// The server's movie and series genres, for the profile's genre filter.
  RatingGenresProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ratingGenresProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ratingGenresHash();

  @$internal
  @override
  $FutureProviderElement<List<String>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<String>> create(Ref ref) {
    return ratingGenres(ref);
  }
}

String _$ratingGenresHash() => r'54b4bd4936b459ceed46673ad837132f3dd20c77';
