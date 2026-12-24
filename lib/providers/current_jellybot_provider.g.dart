// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'current_jellybot_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether there is a JellyBot for the signed-in account. Everything about JellyBot asks this first, and shows nothing
/// without one. A JellyBot that is down, or a plugin that does not answer for a moment, is still there.

@ProviderFor(hasJellybot)
final hasJellybotProvider = HasJellybotProvider._();

/// Whether there is a JellyBot for the signed-in account. Everything about JellyBot asks this first, and shows nothing
/// without one. A JellyBot that is down, or a plugin that does not answer for a moment, is still there.

final class HasJellybotProvider extends $FunctionalProvider<bool, bool, bool> with $Provider<bool> {
  /// Whether there is a JellyBot for the signed-in account. Everything about JellyBot asks this first, and shows nothing
  /// without one. A JellyBot that is down, or a plugin that does not answer for a moment, is still there.
  HasJellybotProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hasJellybotProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hasJellybotHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return hasJellybot(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<bool>(value));
  }
}

String _$hasJellybotHash() => r'67b6fa6e27cf783f4c79908e82abdc3618daddcb';

/// The JellyBot of the signed-in account. Its server is asked at the start, after a sign-in or a new address, when the
/// admin changes it, and once more when the gate refuses; until then what it said last holds. As long as it gave no clear
/// answer, it is asked again when the socket connects and when the app is back online.

@ProviderFor(CurrentJellybot)
final currentJellybotProvider = CurrentJellybotProvider._();

/// The JellyBot of the signed-in account. Its server is asked at the start, after a sign-in or a new address, when the
/// admin changes it, and once more when the gate refuses; until then what it said last holds. As long as it gave no clear
/// answer, it is asked again when the socket connects and when the app is back online.
final class CurrentJellybotProvider extends $NotifierProvider<CurrentJellybot, JellybotConnection?> {
  /// The JellyBot of the signed-in account. Its server is asked at the start, after a sign-in or a new address, when the
  /// admin changes it, and once more when the gate refuses; until then what it said last holds. As long as it gave no clear
  /// answer, it is asked again when the socket connects and when the app is back online.
  CurrentJellybotProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentJellybotProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentJellybotHash();

  @$internal
  @override
  CurrentJellybot create() => CurrentJellybot();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(JellybotConnection? value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<JellybotConnection?>(value));
  }
}

String _$currentJellybotHash() => r'fe89259d6554a3eeec2cea6d86be6a8918aa39a5';

/// The JellyBot of the signed-in account. Its server is asked at the start, after a sign-in or a new address, when the
/// admin changes it, and once more when the gate refuses; until then what it said last holds. As long as it gave no clear
/// answer, it is asked again when the socket connects and when the app is back online.

abstract class _$CurrentJellybot extends $Notifier<JellybotConnection?> {
  JellybotConnection? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<JellybotConnection?, JellybotConnection?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<JellybotConnection?, JellybotConnection?>,
              JellybotConnection?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
