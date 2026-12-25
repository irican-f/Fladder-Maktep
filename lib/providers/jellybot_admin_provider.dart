import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';

part 'jellybot_admin_provider.g.dart';

/// Read-side providers for the jellybot admin pages. Mutations live in the
/// pages themselves (existing section convention) and invalidate these.
@riverpod
Future<List<ApiClientDto>> jellybotApiClients(Ref ref) async {
  final api = ref.watch(jellybotApiProvider);
  final response = await api.apiApiClientsGet();
  if (!response.isSuccessful || response.body == null) {
    throw StateError('Failed to load API clients (HTTP ${response.statusCode})');
  }
  return response.body!;
}

@riverpod
Future<List<IProvider>> jellybotAllProviders(Ref ref) async {
  final api = ref.watch(jellybotApiProvider);
  final response = await api.apiProvidersAllGet();
  if (!response.isSuccessful || response.body == null) {
    throw StateError('Failed to load providers (HTTP ${response.statusCode})');
  }
  return response.body!;
}

/// Whether JellyBot keeps one TV source of its own. A newer one has it on its providers, and no such address: it
/// answers 404 or its web page.
@riverpod
Future<bool> jellybotHasLiveTvSource(Ref ref) async {
  try {
    return (await ref.watch(jellybotApiProvider).apiSettingsLiveTvSourceGet()).statusCode != 404;
  } on http.ClientException {
    // No answer: the page says so.
    return true;
  } catch (_) {
    return false;
  }
}

/// The countries a TV provider has channels for.
@riverpod
Future<List<String>> jellybotTvCountries(Ref ref, String providerId) async =>
    (await ref.watch(jellybotApiProvider).apiLiveTvAdminProvidersIdCountriesGet(id: providerId)).body ?? const [];

@riverpod
Future<LiveTvSourceResult> jellybotLiveTvSource(Ref ref) async {
  final api = ref.watch(jellybotApiProvider);
  final response = await api.apiSettingsLiveTvSourceGet();
  if (!response.isSuccessful || response.body == null) {
    throw StateError('Failed to load Live TV source (HTTP ${response.statusCode})');
  }
  return response.body!;
}

@riverpod
Future<List<String>> jellybotLiveTvCountries(Ref ref) async {
  final api = ref.watch(jellybotApiProvider);
  final response = await api.apiSettingsLiveTvSourceCountriesGet();
  if (!response.isSuccessful || response.body == null) {
    return const <String>[];
  }
  return response.body!;
}
