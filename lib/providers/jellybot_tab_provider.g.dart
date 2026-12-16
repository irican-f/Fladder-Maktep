// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'jellybot_tab_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The JellyBot page's active tab, kept across visits so "Voir mes ajouts" can open Mes ajouts from anywhere.

@ProviderFor(JellybotActiveTab)
final jellybotActiveTabProvider = JellybotActiveTabProvider._();

/// The JellyBot page's active tab, kept across visits so "Voir mes ajouts" can open Mes ajouts from anywhere.
final class JellybotActiveTabProvider
    extends $NotifierProvider<JellybotActiveTab, JellybotTab> {
  /// The JellyBot page's active tab, kept across visits so "Voir mes ajouts" can open Mes ajouts from anywhere.
  JellybotActiveTabProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jellybotActiveTabProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jellybotActiveTabHash();

  @$internal
  @override
  JellybotActiveTab create() => JellybotActiveTab();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(JellybotTab value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<JellybotTab>(value),
    );
  }
}

String _$jellybotActiveTabHash() => r'55a44691b0eecb5feed94c4e2bb589ef57ba1b0b';

/// The JellyBot page's active tab, kept across visits so "Voir mes ajouts" can open Mes ajouts from anywhere.

abstract class _$JellybotActiveTab extends $Notifier<JellybotTab> {
  JellybotTab build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<JellybotTab, JellybotTab>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<JellybotTab, JellybotTab>,
              JellybotTab,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
