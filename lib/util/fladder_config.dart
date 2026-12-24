import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/services.dart';

import 'package:shared_preferences/shared_preferences.dart';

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
  int _addSearchFailuresAllowed = 7;
  int _addSearchPauseMilliseconds = 1000;

  static void fromJson(Map<String, dynamic> json) => _instance = FladderConfig._fromJson(json);

  static bool _bundledConfigLoaded = false;

  /// Loads [config/config.json] from the asset bundle (all platforms), overlaid
  /// with the git-ignored [config/config.local.json] holding private values
  /// (e.g. the Jellybot access tokens) that must stay out of the repository.
  static Future<void> loadBundledConfig({SharedPreferences? sharedPreferences, bool force = false}) async {
    if (_bundledConfigLoaded && !force) return;
    final (base, local) = await (
      _loadJsonAsset('config/config.json', logFailure: true),
      _loadJsonAsset('config/config.local.json'),
    ).wait;
    if (base != null || local != null) {
      fromJson({...?base, ...?local});
    }
    await _applySavedJellybotToken(sharedPreferences: sharedPreferences);
    _bundledConfigLoaded = true;
  }

  static const jellybotAccessTokenIdKey = 'jellybotAccessTokenId';
  static const jellybotAccessTokenKey = 'jellybotAccessToken';

  /// A JellyBot token saved in the app's settings wins over the bundled one: TV builds bundle none.
  static Future<void> _applySavedJellybotToken({SharedPreferences? sharedPreferences}) async {
    final prefs = sharedPreferences ?? await SharedPreferences.getInstance();
    final tokenId = prefs.getString(jellybotAccessTokenIdKey);
    final token = prefs.getString(jellybotAccessTokenKey);
    if (tokenId != null) {
      jellybotAccessTokenId = tokenId.isEmpty ? null : tokenId;
    }
    if (token != null) {
      jellybotAccessToken = token.isEmpty ? null : token;
    }
  }

  /// Saves a JellyBot token value from the settings and applies it right away; empty clears it.
  static Future<void> saveJellybotToken(SharedPreferences prefs, {required String key, required String value}) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, trimmed);
    }
    if (key == jellybotAccessTokenIdKey) {
      jellybotAccessTokenId = trimmed.isEmpty ? null : trimmed;
    } else {
      jellybotAccessToken = trimmed.isEmpty ? null : trimmed;
    }
  }

  static Future<Map<String, dynamic>?> _loadJsonAsset(String path, {bool logFailure = false}) async {
    try {
      return jsonDecode(await rootBundle.loadString(path)) as Map<String, dynamic>;
    } catch (e, stackTrace) {
      if (logFailure) {
        developer.log('Failed to load $path', error: e, stackTrace: stackTrace);
      }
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
    return config;
  }
}
