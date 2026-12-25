import 'dart:async';
import 'dart:io';

import 'package:chopper/chopper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/jellyfin_json_converter.dart';

part 'jellybot_api_provider.g.dart';

/// What the gate in front of JellyBot refused, and what passed instead: see [CurrentJellybot].
typedef JellybotRefusals = ({
  Future<JellybotConnection?> Function(JellybotConnection refused) after,
  Future<void> Function(JellybotConnection passed) passedInstead,
});

/// Builds a client of [jellybot] that shows its gate the access tokens and, on calls that don't name one, the
/// [userToken] of the signed-in Jellyfin user: JellyBot checks who calls every endpoint, admin ones included. Also
/// used by the background worker. Without a [jellybot] every call throws [JellybotNotSetUp] and nothing leaves.
Jellybot createJellybotClient(
  JellybotConnection? jellybot, {
  String? userToken,
  JellybotRefusals? refusals,
  @visibleForTesting bool isWeb = kIsWeb,
}) => Jellybot.create(
  baseUrl: Uri.parse(jellybot?.url ?? 'http://jellybot.invalid'),
  // Large answers, the live TV channels, are read off the UI thread.
  converter: const JellyfinFastJsonConverter(),
  httpClient: _NoRedirects(jellybot == null ? null : _createHttpClient(jellybot)),
  interceptors: [
    _AccessTokenInterceptor(jellybot, userToken, refusals, isWeb),
    // Level.headers would log the access tokens — keep at basic.
    if (kDebugMode) HttpLoggingInterceptor(level: Level.basic),
  ],
);

/// There is no JellyBot for this account: whoever sees this should have asked [hasJellybotProvider] first.
class JellybotNotSetUp implements Exception {
  const JellybotNotSetUp();

  @override
  String toString() => 'JellyBot is not set up';
}

@riverpod
class JellybotApi extends _$JellybotApi {
  @override
  Jellybot build() {
    final current = ref.read(currentJellybotProvider.notifier);
    final account = ref.watch(userProvider.select(jellybotAccountOf));
    return createJellybotClient(
      ref.watch(currentJellybotProvider),
      userToken: ref.watch(userProvider.select((user) => user?.credentials.token)),
      refusals: (
        after: (refused) => current.afterRefusal(refused, account),
        passedInstead: (passed) => current.passedInstead(passed, account),
      ),
    );
  }
}

/// Shows the gate the tokens that came with the address. Refused, it tries once with what the server says now.
class _AccessTokenInterceptor implements Interceptor {
  final JellybotConnection? jellybot;
  final String? userToken;
  final JellybotRefusals? refusals;
  final bool isWeb;
  const _AccessTokenInterceptor(this.jellybot, this.userToken, this.refusals, this.isWeb);

  @override
  FutureOr<Response<BodyType>> intercept<BodyType>(Chain<BodyType> chain) async {
    final jellybot = this.jellybot;
    if (jellybot == null) throw const JellybotNotSetUp();
    final request = chain.request.copyWith(
      headers: jellyfinTokenAsAuthorization(chain.request.headers, fallbackToken: userToken),
    );
    Future<Response<BodyType>> show(JellybotConnection to) async => chain.proceed(
      to.hasTokens
          ? applyHeaders(request.copyWith(baseUri: Uri.parse(to.url)), {
              'P-Access-Token-Id': to.tokenId!,
              'P-Access-Token': to.token!,
            })
          : request.copyWith(baseUri: Uri.parse(to.url)),
    );

    final Response<BodyType> response;
    try {
      response = await show(jellybot);
    } on http.ClientException {
      // A browser hides the answer of a gate that refuses: it sends no CORS header.
      final next = isWeb ? await refusals?.after(jellybot) : null;
      // Or the network failed once it had arrived: what adds or changes something is not sent twice.
      if (next == null || request.method != HttpMethod.Get) rethrow;
      return show(next);
    }
    if (!_isRefused(response)) return response;
    final next = await refusals?.after(jellybot);
    if (next == null) return response;
    final second = await show(next);
    if (!_isRefused(second)) {
      await refusals?.passedInstead(next);
    }
    return second;
  }

  /// 401 and 403, or the way to the gate's sign-in page.
  static bool _isRefused(Response<dynamic> response) =>
      response.statusCode == 401 || response.statusCode == 403 || response.statusCode ~/ 100 == 3;
}

/// Moves the user's Jellyfin token from the generated client's `X-Jellyfin-Token` header into
/// `Authorization: MediaBrowser Token="…"`: Pangolin answers the browser's CORS preflight with a fixed header list
/// that allows Authorization but not custom headers, so on web the custom header would block every call.
/// Calls without that header (the generated client only declares it on user endpoints) get [fallbackToken].
@visibleForTesting
Map<String, String> jellyfinTokenAsAuthorization(Map<String, String> headers, {String? fallbackToken}) {
  final named = headers['X-Jellyfin-Token'];
  final token = named == null || named.isEmpty ? fallbackToken : named;
  if (token == null || token.isEmpty) {
    // An empty custom header would still fail Pangolin's CORS preflight on web.
    return named == null ? headers : {...headers}
      ..remove('X-Jellyfin-Token');
  }
  return {
    for (final entry in headers.entries)
      if (entry.key != 'X-Jellyfin-Token') entry.key: entry.value,
    'Authorization': 'MediaBrowser Token="$token"',
  };
}

/// Any certificate is accepted, except where access tokens go.
http.Client _createHttpClient(JellybotConnection jellybot) {
  if (kIsWeb) return http.Client();

  final httpClient = HttpClient();
  if (!jellybot.hasTokens) {
    httpClient.badCertificateCallback = (X509Certificate cert, String host, int port) => true;
  }
  return IOClient(httpClient);
}

/// The tokens go where they were sent, and nowhere a redirect points to.
class _NoRedirects extends http.BaseClient {
  final http.Client? inner;
  _NoRedirects(this.inner);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      inner?.send(request..followRedirects = false) ?? (throw const JellybotNotSetUp());

  @override
  void close() => inner?.close();
}
