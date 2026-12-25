import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/services.dart';

class FladderConfig {
  static FladderConfig _instance = FladderConfig._();
  FladderConfig._();

  static String? get baseUrl => _instance._baseUrl;
  static set baseUrl(String? value) => _instance._baseUrl = value;
  String? _baseUrl;

  static String? get jellybotBaseUrl => _instance._jellybotBaseUrl;
  static set jellybotBaseUrl(String? value) => _instance._jellybotBaseUrl = value;
  String? _jellybotBaseUrl;

  static String? get jellybotAccessTokenId => _instance._jellybotAccessTokenId;
  static set jellybotAccessTokenId(String? value) => _instance._jellybotAccessTokenId = value;
  String? _jellybotAccessTokenId;

  static String? get jellybotAccessToken => _instance._jellybotAccessToken;
  static set jellybotAccessToken(String? value) => _instance._jellybotAccessToken = value;
  String? _jellybotAccessToken;

  static String? get seerrBaseUrl => _instance._seerrBaseUrl;
  static set seerrBaseUrl(String? value) => _instance._seerrBaseUrl = value;
  String? _seerrBaseUrl;

  /// Ajouter, while the sites answer: how long one answer of JellyBot is waited for (it holds it 10 s by default), how many in a
  /// row may fail before the search is given up, and the pause after the first failure, doubled after each one: about a minute
  /// in all, less than JellyBot keeps a search (120 s by default).
  static Duration get addSearchPatience => Duration(seconds: _instance._addSearchPatienceSeconds);
  static int get addSearchFailuresAllowed => _instance._addSearchFailuresAllowed;
  static Duration get addSearchPause => Duration(milliseconds: _instance._addSearchPauseMilliseconds);
  int _addSearchPatienceSeconds = 30;

  /// JellyBot refused: how long before the server is asked again whether its tokens changed.
  static Duration get jellybotRefusalPause => Duration(seconds: _instance._jellybotRefusalPauseSeconds);
  int _jellybotRefusalPauseSeconds = 60;
  int _addSearchFailuresAllowed = 7;
  int _addSearchPauseMilliseconds = 1000;

  /// Live TV: how long the link of a channel is waited for, how long after a dead link was replaced another one may be, and
  /// how many of the channels watched last are kept.
  static Duration get liveTvLinkPatience => Duration(seconds: _instance._liveTvLinkPatienceSeconds);
  static Duration get liveTvRenewalPause => Duration(seconds: _instance._liveTvRenewalPauseSeconds);
  static int get liveTvRecentChannels => _instance._liveTvRecentChannels;
  int _liveTvLinkPatienceSeconds = 20;
  int _liveTvRenewalPauseSeconds = 60;
  int _liveTvRecentChannels = 10;

  static void fromJson(Map<String, dynamic> json) => _instance = FladderConfig._fromJson(json);

  static bool _bundledConfigLoaded = false;

  /// Loads [config/config.json] from the asset bundle (all platforms). Nothing about JellyBot is in there: the
  /// JellyMaktep plugin gives it to signed-in users.
  static Future<void> loadBundledConfig({bool force = false}) async {
    if (_bundledConfigLoaded && !force) return;
    final base = await _loadJsonAsset('config/config.json');
    if (base != null || _local.isNotEmpty) {
      fromJson({...?base, ..._local});
    }
    _bundledConfigLoaded = true;
  }

  /// Development only: the git-ignored [config/config.local.json], given with
  /// `--dart-define-from-file=config/config.local.json`. A release holds none of it, even when it is given.
  static final Map<String, dynamic> _local = kReleaseMode
      ? const {}
      : ({
          'baseUrl': const String.fromEnvironment('baseUrl'),
          'seerrBaseUrl': const String.fromEnvironment('seerrBaseUrl'),
          'jellybotBaseUrl': const String.fromEnvironment('jellybotBaseUrl'),
          'jellybotAccessTokenId': const String.fromEnvironment('jellybotAccessTokenId'),
          'jellybotAccessToken': const String.fromEnvironment('jellybotAccessToken'),
        }..removeWhere((_, value) => value.isEmpty));

  static Future<Map<String, dynamic>?> _loadJsonAsset(String path) async {
    try {
      return jsonDecode(await rootBundle.loadString(path)) as Map<String, dynamic>;
    } catch (e, stackTrace) {
      developer.log('Failed to load $path', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  factory FladderConfig._fromJson(Map<String, dynamic> json) {
    final config = FladderConfig._();
    final newUrl = json['baseUrl'] as String?;
    final newSeerrUrl = json['seerrBaseUrl'] as String?;

    config._baseUrl = newUrl?.isEmpty == true ? null : newUrl;
    config._seerrBaseUrl = newSeerrUrl?.isEmpty == true ? null : newSeerrUrl;
    final jellybotUrl = json['jellybotBaseUrl'] as String?;
    config._jellybotBaseUrl = jellybotUrl?.isEmpty == true ? null : jellybotUrl;
    final jellybotAccessTokenId = json['jellybotAccessTokenId'] as String?;
    config._jellybotAccessTokenId = jellybotAccessTokenId?.isEmpty == true ? null : jellybotAccessTokenId;
    final jellybotAccessToken = json['jellybotAccessToken'] as String?;
    config._jellybotAccessToken = jellybotAccessToken?.isEmpty == true ? null : jellybotAccessToken;
    config._addSearchPatienceSeconds = json['addSearchPatienceSeconds'] as int? ?? config._addSearchPatienceSeconds;
    config._addSearchFailuresAllowed = json['addSearchFailuresAllowed'] as int? ?? config._addSearchFailuresAllowed;
    config._addSearchPauseMilliseconds =
        json['addSearchPauseMilliseconds'] as int? ?? config._addSearchPauseMilliseconds;
    config._jellybotRefusalPauseSeconds = json['jellybotRefusalPauseSeconds'] as int? ?? config._jellybotRefusalPauseSeconds;
    config._liveTvLinkPatienceSeconds =
        json['liveTvLinkPatienceSeconds'] as int? ?? config._liveTvLinkPatienceSeconds;
    config._liveTvRenewalPauseSeconds =
        json['liveTvRenewalPauseSeconds'] as int? ?? config._liveTvRenewalPauseSeconds;
    config._liveTvRecentChannels = json['liveTvRecentChannels'] as int? ?? config._liveTvRecentChannels;
    return config;
  }
}
