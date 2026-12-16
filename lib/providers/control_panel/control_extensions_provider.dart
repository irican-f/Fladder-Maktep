import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/notifications/notification_feed.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/notification_feed_provider.dart';

part 'control_extensions_provider.g.dart';

/// An installed plugin and the name of its dashboard page, if it has one.
typedef InstalledPlugin = ({PluginInfo info, String? configPage});

/// Jellyfin's installed plugins (`GET /Plugins`), old versions left out, with their configuration page.
@riverpod
class InstalledPlugins extends _$InstalledPlugins {
  @override
  Future<List<InstalledPlugin>> build() async {
    final api = ref.read(jellyApiProvider).api;
    final plugins = (await api.pluginsGet()).body ?? const <PluginInfo>[];
    final pages = (await api.webConfigurationPagesGet()).body ?? const <ConfigurationPageInfo>[];
    String key(String? id) => (id ?? '').replaceAll('-', '').toLowerCase();
    final pageByPlugin = <String, String>{};
    for (final page in pages) {
      if (page.name case final name?) pageByPlugin.putIfAbsent(key(page.pluginId), () => name);
    }
    return [
      for (final plugin in plugins)
        if (plugin.status != PluginStatus.superseded && plugin.status != PluginStatus.superceded)
          (info: plugin, configPage: pageByPlugin[key(plugin.id)]),
    ];
  }

  Future<void> setEnabled(PluginInfo plugin, bool enabled) async {
    final api = ref.read(jellyApiProvider).api;
    final response = enabled
        ? await api.pluginsPluginIdVersionEnablePost(pluginId: plugin.id, version: plugin.version)
        : await api.pluginsPluginIdVersionDisablePost(pluginId: plugin.id, version: plugin.version);
    ref.invalidateSelf();
    if (!response.isSuccessful) {
      throw Exception('${response.statusCode}: ${response.error}');
    }
  }
}

/// JellyMaktep's admin messages in display order.
@riverpod
class AdminMessages extends _$AdminMessages {
  NotificationsClient get _client => ref.read(notificationsClientProvider);

  @override
  Future<List<ServerMessage>> build() => _client.messages();

  Future<void> save(ServerMessage message) => _reloadAfter(_client.saveMessage(message));

  Future<void> delete(String id) => _reloadAfter(_client.deleteMessage(id));

  Future<void> broadcast(String text) => _reloadAfter(_client.broadcast(text));

  /// Moves the message at [from] by [by] places (-1 up, 1 down).
  Future<void> move(int from, int by) {
    final list = [...?state.value];
    final to = from + by;
    if (to < 0 || to >= list.length) return Future.value();
    list.insert(to, list.removeAt(from));
    state = AsyncData(list);
    return _reloadAfter(_client.orderMessages([for (final message in list) message.id]));
  }

  Future<void> _reloadAfter(Future<void> call) async {
    try {
      await call;
    } finally {
      ref.invalidateSelf();
    }
  }
}
