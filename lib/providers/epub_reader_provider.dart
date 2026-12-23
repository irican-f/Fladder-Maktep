import 'dart:async';
import 'dart:developer';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/books/epub/epub_archive.dart';
import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/models/books/epub/epub_content.dart';
import 'package:fladder/models/books/epub/epub_parser.dart';
import 'package:fladder/models/books/epub/epub_progress.dart';
import 'package:fladder/models/books/epub/epub_reader_settings.dart';
import 'package:fladder/models/books/epub_position.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/sync_provider_books.dart';
import 'package:fladder/providers/sync_provider.dart';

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

  /// Formats and variants that can leave the page visible behind the picture.
  bool mayBeTransparent(String url) {
    final bytes = imageBytes(url);
    if (bytes == null || bytes.length < 32) {
      return false;
    }
    String text(int from, int to) => String.fromCharCodes(bytes, from, to);
    return switch (text(1, 4)) {
      'PNG' => bytes[25] >= 4 || text(0, bytes.length < 4096 ? bytes.length : 4096).contains('tRNS'),
      'IF8' => true,
      'IFF' => text(12, 16) == 'VP8L' || (text(12, 16) == 'VP8X' && bytes[20] & 0x10 != 0),
      _ => false,
    };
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
  final offline = ref.read(offlineStateProvider);
  final local = await ref.read(localBookProvider)(itemId);
  if (local != null) {
    try {
      final bytes = await local.readAsBytes();
      return EpubFile(await compute(parseEpub, bytes), EpubArchive.open(bytes));
    } catch (e) {
      log('Unable to open the local file: $e');
      if (offline) {
        rethrow;
      }
    }
  } else if (offline) {
    throw const EpubException(EpubProblem.offline);
  }
  final response = await ref.read(jellyApiProvider).itemsItemIdDownloadGet(itemId: itemId);
  if (response.statusCode == 403) {
    throw const EpubException(EpubProblem.forbidden);
  }
  if (!response.isSuccessful) {
    throw Exception('Download failed: ${response.statusCode}');
  }
  final bytes = response.bodyBytes;
  final book = await compute(parseEpub, bytes);
  if (local != null) {
    unawaited(ref.read(syncProvider.notifier).downloadBookAgain(itemId));
  }
  return EpubFile(book, EpubArchive.open(bytes));
}

/// Reports the reading position of one book. [isReread] is its state when it was opened. Nothing is sent in incognito mode.
@riverpod
EpubProgress epubProgress(Ref ref, String itemId, bool isReread) {
  final positions = ref.read(bookPositionsProvider);
  return EpubProgress(
    isReread: isReread,
    savePosition: (fraction) => positions.save(itemId, EpubPosition.toTicks(fraction)),
    markRead: () => positions.save(itemId, 0, finished: true),
  );
}

@Riverpod(keepAlive: true)
class EpubReaderPreferences extends _$EpubReaderPreferences {
  static const _key = 'epubReaderSettings';

  @override
  EpubReaderSettings build() {
    final stored = ref.read(sharedPreferencesProvider).getString(_key);
    final isTv = ref.read(clientSettingsProvider).forceLeanBackMode || ref.read(argumentsStateProvider).leanBackMode;
    if (stored == null && isTv) {
      final view = PlatformDispatcher.instance.views.first;
      return EpubReaderSettings(fontSize: tvFontSize(view.physicalSize.height / view.devicePixelRatio));
    }
    return EpubReaderSettings.fromJson(stored);
  }

  /// Read from a sofa. TVs count 540 to 1080 points for the same height, so the size follows it.
  static int tvFontSize(double screenHeight) {
    const step = EpubReaderSettings.fontSizeStep;
    return math.max(const EpubReaderSettings().fontSize, (screenHeight * 0.028 / step).round() * step);
  }

  void change(EpubReaderSettings settings) {
    state = settings;
    ref.read(sharedPreferencesProvider).setString(_key, settings.toJson());
  }
}
