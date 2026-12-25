// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'jellybot_live_tv_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Every live TV channel of JellyBot, the ones without a link yet included: opening one asks for it, see
/// `LiveTvOpening`. Empty when JellyBot does not answer, which hides Live TV from the navigation.

@ProviderFor(JellybotLiveTvChannels)
final jellybotLiveTvChannelsProvider = JellybotLiveTvChannelsProvider._();

/// Every live TV channel of JellyBot, the ones without a link yet included: opening one asks for it, see
/// `LiveTvOpening`. Empty when JellyBot does not answer, which hides Live TV from the navigation.
final class JellybotLiveTvChannelsProvider
    extends
        $AsyncNotifierProvider<JellybotLiveTvChannels, List<LiveTvChannelDto>> {
  /// Every live TV channel of JellyBot, the ones without a link yet included: opening one asks for it, see
  /// `LiveTvOpening`. Empty when JellyBot does not answer, which hides Live TV from the navigation.
  JellybotLiveTvChannelsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jellybotLiveTvChannelsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotLiveTvChannelsHash();

  @$internal
  @override
  JellybotLiveTvChannels create() => JellybotLiveTvChannels();
}

String _$jellybotLiveTvChannelsHash() =>
    r'7021fa90f5ed7692ace59f89bc4243e871836e20';

/// Every live TV channel of JellyBot, the ones without a link yet included: opening one asks for it, see
/// `LiveTvOpening`. Empty when JellyBot does not answer, which hides Live TV from the navigation.

abstract class _$JellybotLiveTvChannels
    extends $AsyncNotifier<List<LiveTvChannelDto>> {
  FutureOr<List<LiveTvChannelDto>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<List<LiveTvChannelDto>>, List<LiveTvChannelDto>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<LiveTvChannelDto>>,
                List<LiveTvChannelDto>
              >,
              AsyncValue<List<LiveTvChannelDto>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Provider to check if Live TV channels are available.
/// Used to conditionally show/hide Live TV in navigation.

@ProviderFor(hasJellybotLiveTvChannels)
final hasJellybotLiveTvChannelsProvider = HasJellybotLiveTvChannelsProvider._();

/// Provider to check if Live TV channels are available.
/// Used to conditionally show/hide Live TV in navigation.

final class HasJellybotLiveTvChannelsProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Provider to check if Live TV channels are available.
  /// Used to conditionally show/hide Live TV in navigation.
  HasJellybotLiveTvChannelsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hasJellybotLiveTvChannelsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hasJellybotLiveTvChannelsHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return hasJellybotLiveTvChannels(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$hasJellybotLiveTvChannelsHash() =>
    r'34f642722008f57575f96f4e4b4c4a91676108bb';

/// Named, sorted and ready to be searched: once per answer of JellyBot.

@ProviderFor(liveTvEntries)
final liveTvEntriesProvider = LiveTvEntriesProvider._();

/// Named, sorted and ready to be searched: once per answer of JellyBot.

final class LiveTvEntriesProvider
    extends
        $FunctionalProvider<
          List<LiveTvEntry>,
          List<LiveTvEntry>,
          List<LiveTvEntry>
        >
    with $Provider<List<LiveTvEntry>> {
  /// Named, sorted and ready to be searched: once per answer of JellyBot.
  LiveTvEntriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'liveTvEntriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$liveTvEntriesHash();

  @$internal
  @override
  $ProviderElement<List<LiveTvEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<LiveTvEntry> create(Ref ref) {
    return liveTvEntries(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<LiveTvEntry> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<LiveTvEntry>>(value),
    );
  }
}

String _$liveTvEntriesHash() => r'a1a1eb42a738e6564af7df2b5ac5372671d0a01f';

/// What the signed-in account chose and watched on this device.

@ProviderFor(LiveTvMemories)
final liveTvMemoriesProvider = LiveTvMemoriesProvider._();

/// What the signed-in account chose and watched on this device.
final class LiveTvMemoriesProvider
    extends $NotifierProvider<LiveTvMemories, LiveTvMemory> {
  /// What the signed-in account chose and watched on this device.
  LiveTvMemoriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'liveTvMemoriesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$liveTvMemoriesHash();

  @$internal
  @override
  LiveTvMemories create() => LiveTvMemories();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LiveTvMemory value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LiveTvMemory>(value),
    );
  }
}

String _$liveTvMemoriesHash() => r'b66a68ab5dda336b5eb3fa74538dc1a4f17d9e30';

/// What the signed-in account chose and watched on this device.

abstract class _$LiveTvMemories extends $Notifier<LiveTvMemory> {
  LiveTvMemory build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LiveTvMemory, LiveTvMemory>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LiveTvMemory, LiveTvMemory>,
              LiveTvMemory,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(liveTvFilters)
final liveTvFiltersProvider = LiveTvFiltersProvider._();

final class LiveTvFiltersProvider
    extends $FunctionalProvider<LiveTvFilters, LiveTvFilters, LiveTvFilters>
    with $Provider<LiveTvFilters> {
  LiveTvFiltersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'liveTvFiltersProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$liveTvFiltersHash();

  @$internal
  @override
  $ProviderElement<LiveTvFilters> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LiveTvFilters create(Ref ref) {
    return liveTvFilters(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LiveTvFilters value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LiveTvFilters>(value),
    );
  }
}

String _$liveTvFiltersHash() => r'1ce5505c65243fd90c12dbe861cc8bda0739c63f';

/// The channels left by the filters, and by [query] on the page. The player lists the same ones, without a search.

@ProviderFor(liveTvListed)
final liveTvListedProvider = LiveTvListedFamily._();

/// The channels left by the filters, and by [query] on the page. The player lists the same ones, without a search.

final class LiveTvListedProvider
    extends
        $FunctionalProvider<
          List<LiveTvEntry>,
          List<LiveTvEntry>,
          List<LiveTvEntry>
        >
    with $Provider<List<LiveTvEntry>> {
  /// The channels left by the filters, and by [query] on the page. The player lists the same ones, without a search.
  LiveTvListedProvider._({
    required LiveTvListedFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'liveTvListedProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$liveTvListedHash();

  @override
  String toString() {
    return r'liveTvListedProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<List<LiveTvEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<LiveTvEntry> create(Ref ref) {
    final argument = this.argument as String;
    return liveTvListed(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<LiveTvEntry> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<LiveTvEntry>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LiveTvListedProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$liveTvListedHash() => r'b10be291a7873be4f8e047d6b2588250de3b0340';

/// The channels left by the filters, and by [query] on the page. The player lists the same ones, without a search.

final class LiveTvListedFamily extends $Family
    with $FunctionalFamilyOverride<List<LiveTvEntry>, String> {
  LiveTvListedFamily._()
    : super(
        retry: null,
        name: r'liveTvListedProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The channels left by the filters, and by [query] on the page. The player lists the same ones, without a search.

  LiveTvListedProvider call([String query = '']) =>
      LiveTvListedProvider._(argument: query, from: this);

  @override
  String toString() => r'liveTvListedProvider';
}

@ProviderFor(liveTvRecent)
final liveTvRecentProvider = LiveTvRecentProvider._();

final class LiveTvRecentProvider
    extends
        $FunctionalProvider<
          List<LiveTvEntry>,
          List<LiveTvEntry>,
          List<LiveTvEntry>
        >
    with $Provider<List<LiveTvEntry>> {
  LiveTvRecentProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'liveTvRecentProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$liveTvRecentHash();

  @$internal
  @override
  $ProviderElement<List<LiveTvEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<LiveTvEntry> create(Ref ref) {
    return liveTvRecent(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<LiveTvEntry> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<LiveTvEntry>>(value),
    );
  }
}

String _$liveTvRecentHash() => r'2b0ef94643c489e2e37ecc1e42f21088d2a7abbd';

@ProviderFor(liveTvFavourites)
final liveTvFavouritesProvider = LiveTvFavouritesProvider._();

final class LiveTvFavouritesProvider
    extends
        $FunctionalProvider<
          List<LiveTvEntry>,
          List<LiveTvEntry>,
          List<LiveTvEntry>
        >
    with $Provider<List<LiveTvEntry>> {
  LiveTvFavouritesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'liveTvFavouritesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$liveTvFavouritesHash();

  @$internal
  @override
  $ProviderElement<List<LiveTvEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<LiveTvEntry> create(Ref ref) {
    return liveTvFavourites(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<LiveTvEntry> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<LiveTvEntry>>(value),
    );
  }
}

String _$liveTvFavouritesHash() => r'77f6f6891f191c7b32a4ac25b078f493894a8900';
