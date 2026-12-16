// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'control_extensions_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Jellyfin's installed plugins (`GET /Plugins`), old versions left out, with their configuration page.

@ProviderFor(InstalledPlugins)
final installedPluginsProvider = InstalledPluginsProvider._();

/// Jellyfin's installed plugins (`GET /Plugins`), old versions left out, with their configuration page.
final class InstalledPluginsProvider
    extends $AsyncNotifierProvider<InstalledPlugins, List<InstalledPlugin>> {
  /// Jellyfin's installed plugins (`GET /Plugins`), old versions left out, with their configuration page.
  InstalledPluginsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'installedPluginsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$installedPluginsHash();

  @$internal
  @override
  InstalledPlugins create() => InstalledPlugins();
}

String _$installedPluginsHash() => r'caf1be70a4f14c3589017a057adf48524d05b3d2';

/// Jellyfin's installed plugins (`GET /Plugins`), old versions left out, with their configuration page.

abstract class _$InstalledPlugins
    extends $AsyncNotifier<List<InstalledPlugin>> {
  FutureOr<List<InstalledPlugin>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<List<InstalledPlugin>>, List<InstalledPlugin>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<InstalledPlugin>>,
                List<InstalledPlugin>
              >,
              AsyncValue<List<InstalledPlugin>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// JellyMaktep's admin messages in display order.

@ProviderFor(AdminMessages)
final adminMessagesProvider = AdminMessagesProvider._();

/// JellyMaktep's admin messages in display order.
final class AdminMessagesProvider
    extends $AsyncNotifierProvider<AdminMessages, List<ServerMessage>> {
  /// JellyMaktep's admin messages in display order.
  AdminMessagesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminMessagesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminMessagesHash();

  @$internal
  @override
  AdminMessages create() => AdminMessages();
}

String _$adminMessagesHash() => r'75248808508c824516c571e481d4f442ee86da3e';

/// JellyMaktep's admin messages in display order.

abstract class _$AdminMessages extends $AsyncNotifier<List<ServerMessage>> {
  FutureOr<List<ServerMessage>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<ServerMessage>>, List<ServerMessage>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<ServerMessage>>, List<ServerMessage>>,
              AsyncValue<List<ServerMessage>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
