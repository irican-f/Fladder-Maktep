// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_feed_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(notificationsClient)
final notificationsClientProvider = NotificationsClientProvider._();

final class NotificationsClientProvider
    extends
        $FunctionalProvider<
          NotificationsClient,
          NotificationsClient,
          NotificationsClient
        >
    with $Provider<NotificationsClient> {
  NotificationsClientProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'notificationsClientProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$notificationsClientHash();

  @$internal
  @override
  $ProviderElement<NotificationsClient> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NotificationsClient create(Ref ref) {
    return notificationsClient(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NotificationsClient value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NotificationsClient>(value),
    );
  }
}

String _$notificationsClientHash() =>
    r'204b395eeee20bb4193defd560c71dfa4f5f3513';

/// My feed's newest page: the inbox, the bell count and the popups. It is also the plugin check: null (no plugin,
/// or the server could not answer) hides the bell and keeps JellyBot's own notifications page.
/// Reloads on the plugin's websocket signal, on a socket reconnect, and after each background check.

@ProviderFor(NotificationFeed)
final notificationFeedProvider = NotificationFeedProvider._();

/// My feed's newest page: the inbox, the bell count and the popups. It is also the plugin check: null (no plugin,
/// or the server could not answer) hides the bell and keeps JellyBot's own notifications page.
/// Reloads on the plugin's websocket signal, on a socket reconnect, and after each background check.
final class NotificationFeedProvider
    extends $AsyncNotifierProvider<NotificationFeed, FeedPage?> {
  /// My feed's newest page: the inbox, the bell count and the popups. It is also the plugin check: null (no plugin,
  /// or the server could not answer) hides the bell and keeps JellyBot's own notifications page.
  /// Reloads on the plugin's websocket signal, on a socket reconnect, and after each background check.
  NotificationFeedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'notificationFeedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$notificationFeedHash();

  @$internal
  @override
  NotificationFeed create() => NotificationFeed();
}

String _$notificationFeedHash() => r'7ebc95ee3a029a35070528cfb5cdb4278e882430';

/// My feed's newest page: the inbox, the bell count and the popups. It is also the plugin check: null (no plugin,
/// or the server could not answer) hides the bell and keeps JellyBot's own notifications page.
/// Reloads on the plugin's websocket signal, on a socket reconnect, and after each background check.

abstract class _$NotificationFeed extends $AsyncNotifier<FeedPage?> {
  FutureOr<FeedPage?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<FeedPage?>, FeedPage?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<FeedPage?>, FeedPage?>,
              AsyncValue<FeedPage?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The server's "new in the library" preference, for the settings switch; null without the plugin.

@ProviderFor(NewMediaPreference)
final newMediaPreferenceProvider = NewMediaPreferenceProvider._();

/// The server's "new in the library" preference, for the settings switch; null without the plugin.
final class NewMediaPreferenceProvider
    extends $AsyncNotifierProvider<NewMediaPreference, bool?> {
  /// The server's "new in the library" preference, for the settings switch; null without the plugin.
  NewMediaPreferenceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'newMediaPreferenceProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$newMediaPreferenceHash();

  @$internal
  @override
  NewMediaPreference create() => NewMediaPreference();
}

String _$newMediaPreferenceHash() =>
    r'0da434c9e6c620df0c76e0206c048f86f697c9b9';

/// The server's "new in the library" preference, for the settings switch; null without the plugin.

abstract class _$NewMediaPreference extends $AsyncNotifier<bool?> {
  FutureOr<bool?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<bool?>, bool?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<bool?>, bool?>,
              AsyncValue<bool?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The feed as it is shown: nothing of JellyBot without one.

@ProviderFor(shownNotificationFeed)
final shownNotificationFeedProvider = ShownNotificationFeedProvider._();

/// The feed as it is shown: nothing of JellyBot without one.

final class ShownNotificationFeedProvider
    extends $FunctionalProvider<FeedPage?, FeedPage?, FeedPage?>
    with $Provider<FeedPage?> {
  /// The feed as it is shown: nothing of JellyBot without one.
  ShownNotificationFeedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'shownNotificationFeedProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shownNotificationFeedHash();

  @$internal
  @override
  $ProviderElement<FeedPage?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FeedPage? create(Ref ref) {
    return shownNotificationFeed(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FeedPage? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FeedPage?>(value),
    );
  }
}

String _$shownNotificationFeedHash() =>
    r'76039d3cd7d33ec1a7823010d1899a1fd716a181';
