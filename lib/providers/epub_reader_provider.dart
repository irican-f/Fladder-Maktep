import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/books/epub/epub_archive.dart';
import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/models/books/epub/epub_content.dart';
import 'package:fladder/models/books/epub/epub_parser.dart';
import 'package:fladder/models/books/epub/epub_progress.dart';
import 'package:fladder/models/books/epub/epub_reader_settings.dart';
import 'package:fladder/models/books/epub_position.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/incognito_mode_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'epub_reader_provider.g.dart';

/// A parsed book, and its file for the images.
class EpubFile {
  final EpubBook book;
  final EpubArchive _archive;
  EpubFile(this.book, this._archive);

  /// Recent images: the same bytes must come back for Flutter's image cache to recognise them.
  final _images = <String, Uint8List>{};
  static const _keptImages = 20;

  /// Bytes of an `epub:` link; null for anything else, in particular a web address.
  Uint8List? imageBytes(String url) {
    final path = parseEpubUrl(url)?.path;
    if (path == null) {
      return null;
    }
    final bytes = _images.remove(path) ?? _archive.bytes(path);
    if (bytes == null) {
      return null;
    }
    if (_images.length >= _keptImages) {
      _images.remove(_images.keys.first);
    }
    return _images[path] = bytes;
  }

  ImageProvider? image(String url) {
    final bytes = imageBytes(url);
    // Scans can be far larger than any screen.
    return bytes == null || bytes.isEmpty
        ? null
        : ResizeImage(MemoryImage(bytes), width: 1600, height: 3200, policy: ResizeImagePolicy.fit);
  }
}

/// Downloads and parses a book, in memory only. Fails with an [EpubException] when the file itself is the problem.
@riverpod
Future<EpubFile> epubFile(Ref ref, String itemId) async {
  final response = await ref.read(jellyApiProvider).itemsItemIdDownloadGet(itemId: itemId);
  if (!response.isSuccessful) {
    throw Exception('Download failed: ${response.statusCode}');
  }
  final bytes = response.bodyBytes;
  final book = await compute(parseEpub, bytes);
  return EpubFile(book, EpubArchive.open(bytes));
}

/// Reports the reading position of one book. [isReread] is its state when it was opened. Nothing is sent in incognito mode.
///
/// Not the "playback stopped" report: Jellyfin may answer it by marking a book read, at position 0, and never dates it.
@riverpod
EpubProgress epubProgress(Ref ref, String itemId, bool isReread) {
  final api = ref.read(jellyApiProvider);
  final userId = ref.read(userProvider)?.id;
  final user = ref.read(userProvider.notifier);
  return EpubProgress(
    isReread: isReread || ref.read(incognitoProvider),
    savePosition: (fraction) async {
      final response = await api.api.userItemsItemIdUserDataPost(
        userId: userId,
        itemId: itemId,
        body: UpdateUserItemDataDto(
          playbackPositionTicks: EpubPosition.toTicks(fraction),
          played: false,
          lastPlayedDate: DateTime.now().toUtc(),
        ),
      );
      if (!response.isSuccessful) {
        throw Exception('Position refused: ${response.statusCode}');
      }
    },
    markRead: () => user.markAsPlayed(true, itemId),
  );
}

@Riverpod(keepAlive: true)
class EpubReaderPreferences extends _$EpubReaderPreferences {
  static const _key = 'epubReaderSettings';

  @override
  EpubReaderSettings build() => EpubReaderSettings.fromJson(ref.read(sharedPreferencesProvider).getString(_key));

  void change(EpubReaderSettings settings) {
    state = settings;
    ref.read(sharedPreferencesProvider).setString(_key, settings.toJson());
  }
}
