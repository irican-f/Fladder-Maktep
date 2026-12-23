// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'repaired_chapters_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Repaired chapters the user was offered and left aside, by id: they are not offered again. Kept on the device.

@ProviderFor(RepairedChaptersLeft)
final repairedChaptersLeftProvider = RepairedChaptersLeftProvider._();

/// Repaired chapters the user was offered and left aside, by id: they are not offered again. Kept on the device.
final class RepairedChaptersLeftProvider extends $NotifierProvider<RepairedChaptersLeft, Set<String>> {
  /// Repaired chapters the user was offered and left aside, by id: they are not offered again. Kept on the device.
  RepairedChaptersLeftProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'repairedChaptersLeftProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$repairedChaptersLeftHash();

  @$internal
  @override
  RepairedChaptersLeft create() => RepairedChaptersLeft();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String> value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<Set<String>>(value));
  }
}

String _$repairedChaptersLeftHash() => r'9877a3d31ed81c19f6e1a9e548b705493d0103c3';

/// Repaired chapters the user was offered and left aside, by id: they are not offered again. Kept on the device.

abstract class _$RepairedChaptersLeft extends $Notifier<Set<String>> {
  Set<String> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Set<String>, Set<String>>;
    final element =
        ref.element as $ClassProviderElement<AnyNotifier<Set<String>, Set<String>>, Set<String>, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
