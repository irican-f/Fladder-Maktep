import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/incognito_mode_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/sync_provider_books.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/util/localization_helper.dart';

part 'book_positions_provider.g.dart';

/// Where a user stopped in a book, kept on the device until the server has it.
class BookPosition {
  const BookPosition({
    required this.userId,
    required this.bookId,
    required this.ticks,
    required this.at,
    this.finished = false,
  });

  final String userId;
  final String bookId;
  final int ticks;
  final bool finished;

  /// When it was read, not when it is sent.
  final DateTime at;

  String get key => '$userId/$bookId';

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'bookId': bookId,
    'ticks': ticks,
    'finished': finished,
    'at': at.toIso8601String(),
  };

  static BookPosition? fromJson(Object? json) => switch (json) {
    {
      'userId': final String userId,
      'bookId': final String bookId,
      'ticks': final int ticks,
      'finished': final bool finished,
      'at': final String at,
    }
        when DateTime.tryParse(at) != null =>
      BookPosition(userId: userId, bookId: bookId, ticks: ticks, finished: finished, at: DateTime.parse(at)),
    _ => null,
  };
}

/// State of a book on the server.
typedef ServerPosition = ({DateTime? lastPlayed, bool played});

/// Saves the reading position of the page reader and the EPUB reader. What the server didn't take is kept on the device
/// and sent later, unless the server has something newer.
class BookPositions {
  BookPositions({
    required this.preferences,
    required this.userId,
    required this.incognito,
    required this.send,
    required this.onServer,
    required this.onKept,
    this.onSaved,
  });

  final SharedPreferences preferences;
  final String? Function() userId;
  final bool Function() incognito;

  /// Throws when the server didn't take it.
  final Future<void> Function(BookPosition position) send;

  /// Null when the book no longer exists; throws when the server can't tell.
  final Future<ServerPosition?> Function(String bookId) onServer;

  /// Told once, until a position goes through again.
  final void Function() onKept;

  /// Told of every position, sent or not.
  final void Function(BookPosition position)? onSaved;

  static const _storageKey = 'bookPositionsToSend';
  static const _patience = Duration(seconds: 20);

  late final Map<String, BookPosition> _kept = _load();
  bool _told = false;
  Future<void> _requests = Future.value();

  Map<String, BookPosition> _load() {
    try {
      final stored = jsonDecode(preferences.getString(_storageKey) ?? '[]') as List;
      return {for (final position in stored.map(BookPosition.fromJson).nonNulls) position.key: position};
    } catch (_) {
      return {};
    }
  }

  void _store() =>
      preferences.setString(_storageKey, jsonEncode(_kept.values.map((position) => position.toJson()).toList()));

  /// The position still waiting for the server, if any.
  BookPosition? kept(String bookId) => _kept['${userId()}/$bookId'];

  /// Saves a position. Completes once the server answered or it is known to be kept; never throws.
  Future<void> save(String bookId, int ticks, {bool finished = false}) {
    final user = userId();
    if (user == null || incognito()) {
      return _requests;
    }
    // Kept first: the app can be closed before the answer.
    final position = BookPosition(
      userId: user,
      bookId: bookId,
      ticks: ticks,
      finished: finished,
      at: DateTime.now().toUtc(),
    );
    _kept[position.key] = position;
    _store();
    onSaved?.call(position);
    return _enqueue(() async {
      if (!identical(_kept[position.key], position)) {
        // A newer one follows.
        return;
      }
      if (await _trySend(position)) {
        _told = false;
        unawaited(flush());
      } else if (!_told) {
        _told = true;
        onKept();
      }
    });
  }

  /// Sends what is kept for the signed-in user. Without anything kept, no request is made.
  Future<void> flush() {
    final user = userId();
    if (user == null || incognito() || !_kept.values.any((position) => position.userId == user)) {
      return _requests;
    }
    return _enqueue(() async {
      for (final position in _kept.values.where((position) => position.userId == user).toList()) {
        if (identical(_kept[position.key], position) && !await _sendLater(position)) {
          // The server is still out of reach or refusing: next time.
          return;
        }
      }
    });
  }

  Future<bool> _sendLater(BookPosition position) async {
    final ServerPosition? server;
    try {
      server = await onServer(position.bookId).timeout(_patience);
    } catch (e) {
      log('Unable to compare a kept position: $e');
      return false;
    }
    final outdated =
        server == null ||
        // The same moment: already sent, with a mark.
        !(server.lastPlayed?.isBefore(position.at) ?? true) ||
        // Read stays read.
        (server.played && !position.finished);
    if (outdated) {
      _forget(position);
      return true;
    }
    return _trySend(position);
  }

  Future<bool> _trySend(BookPosition position) async {
    try {
      await send(position).timeout(_patience);
      _forget(position);
      return true;
    } catch (e) {
      log('Reading position kept on the device: $e');
      return false;
    }
  }

  void _forget(BookPosition position) {
    if (identical(_kept[position.key], position)) {
      _kept.remove(position.key);
      _store();
    }
  }

  /// One request at a time, so that an older position never lands after a newer one.
  Future<void> _enqueue(Future<void> Function() request) =>
      _requests = _requests.then((_) => request()).catchError((Object e) => log('Reading position: $e'));
}

@Riverpod(keepAlive: true)
BookPositions bookPositions(Ref ref) {
  final api = ref.read(jellyApiProvider);
  return BookPositions(
    preferences: ref.read(sharedPreferencesProvider),
    userId: () => ref.read(userProvider)?.id,
    incognito: () => ref.read(incognitoProvider),
    send: (position) async {
      // Not the "playback stopped" report: Jellyfin answers it by marking a book read, at position 0, as long as it has
      // not counted its pages, and it never dates it.
      final response = position.finished
          // Past the sync database, which would send it a second time.
          ? await api.api.userPlayedItemsItemIdPost(
              itemId: position.bookId,
              userId: position.userId,
              datePlayed: position.at,
            )
          : await api.api.userItemsItemIdUserDataPost(
              userId: position.userId,
              itemId: position.bookId,
              body: UpdateUserItemDataDto(
                playbackPositionTicks: position.ticks,
                played: false,
                lastPlayedDate: position.at,
              ),
            );
      if (!response.isSuccessful) {
        throw Exception('HTTP ${response.statusCode}');
      }
    },
    onServer: (bookId) async {
      final response = await api.api.itemsItemIdGet(userId: ref.read(userProvider)?.id, itemId: bookId);
      if (response.statusCode == 404) {
        return null;
      }
      final userData = response.bodyOrThrow.userData;
      return (lastPlayed: userData?.lastPlayedDate, played: userData?.played ?? false);
    },
    onSaved: (position) {
      if (!kIsWeb) {
        unawaited(ref.read(syncProvider.notifier).updateBookPosition(position));
      }
    },
    onKept: () {
      final context = ref.read(localizationContextProvider);
      if (context != null && context.mounted) {
        FladderSnack.show(context.localized.bookReaderPositionKept);
      }
    },
  );
}

/// [book] with its reading state of this moment: lists loaded earlier can be behind. Falls back to [book] as it is.
@riverpod
Future<BookModel> Function(BookModel book) currentBook(Ref ref) {
  final api = ref.read(jellyApiProvider);
  final positions = ref.read(bookPositionsProvider);
  return (book) async {
    var current = book;
    try {
      await positions.flush().timeout(const Duration(seconds: 5));
    } on TimeoutException {
      // The kept position is used below.
    }
    try {
      final loaded = (await api.usersUserIdItemsItemIdGet(itemId: book.id).timeout(const Duration(seconds: 8))).body;
      if (loaded is BookModel) {
        current = loaded;
      }
    } catch (e) {
      log('Unable to refresh the book: $e');
    }
    return withKeptPosition(current, positions.kept(book.id));
  };
}

/// A mark made after the position wins over it.
BookModel withKeptPosition(BookModel book, BookPosition? kept) =>
    kept == null || (book.userData.lastPlayed?.isAfter(kept.at) ?? false)
    ? book
    : book.copyWith(
        userData: book.userData.copyWith(
          playbackPositionTicks: kept.finished ? 0 : kept.ticks,
          played: kept.finished,
          lastPlayed: kept.at,
        ),
      );
