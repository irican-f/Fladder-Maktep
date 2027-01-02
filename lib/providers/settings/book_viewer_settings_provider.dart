import 'dart:convert';

import 'package:flutter/widgets.dart';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:screen_brightness/screen_brightness.dart';

import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/util/debouncer.dart';

enum ReadDirection {
  leftToRight,
  rightToLeft;

  String toMap() => name;
  static ReadDirection fromMap(String? map) {
    return ReadDirection.values.firstWhereOrNull((element) => element.name == map) ?? ReadDirection.leftToRight;
  }
}

enum InitZoomState {
  contained,
  covered;

  String toMap() => name;

  static InitZoomState fromMap(String? map) {
    return InitZoomState.values.firstWhereOrNull((element) => element.name == map) ?? InitZoomState.contained;
  }
}

enum GestureCache {
  contained,
  covered;

  String toMap() => name;

  static InitZoomState fromMap(String? map) {
    return InitZoomState.values.firstWhereOrNull((element) => element.name == map) ?? InitZoomState.contained;
  }
}

class BookViewerSettingsModel {
  final double? screenBrightness;

  /// Only for a book without a type, a choice, or strips; no longer changed in the app.
  final ReadDirection readDirection;
  final InitZoomState initZoomState;
  final bool cachePageZoom;
  final bool keepPageZoom;
  final bool disableScrollOnZoom;
  final bool doubleTapZoom;

  /// The black beside a page, and the top and bottom of a strip, turn it too. Off: only the edges of the screen do, in
  /// page mode.
  final bool tapSides;

  /// Width of the vertical strip against the comfortable one for the screen (see BookVerticalReader).
  final double stripWidth;

  /// Offline reading: how many books "Les N prochains" downloads, and the size in MB from which the app asks first.
  final int downloadNext;
  final int downloadAskAbove;

  /// Reading from the server.
  final BookLoadingLimits loading;

  BookViewerSettingsModel({
    this.screenBrightness,
    this.readDirection = ReadDirection.leftToRight,
    this.initZoomState = InitZoomState.contained,
    this.cachePageZoom = false,
    this.keepPageZoom = true,
    this.disableScrollOnZoom = false,
    this.doubleTapZoom = false,
    this.tapSides = false,
    this.stripWidth = 1,
    this.downloadNext = 3,
    this.downloadAskAbove = 500,
    this.loading = const BookLoadingLimits(),
  });

  BookViewerSettingsModel copyWith({
    ValueGetter<double?>? screenBrightness,
    ReadDirection? readDirection,
    InitZoomState? initZoomState,
    bool? cachePageZoom,
    bool? keepPageZoom,
    bool? disableScrollOnZoom,
    bool? doubleTapZoom,
    bool? tapSides,
    double? stripWidth,
    int? downloadNext,
    int? downloadAskAbove,
    BookLoadingLimits? loading,
  }) {
    return BookViewerSettingsModel(
      screenBrightness: screenBrightness != null ? screenBrightness.call() : this.screenBrightness,
      readDirection: readDirection ?? this.readDirection,
      initZoomState: initZoomState ?? this.initZoomState,
      cachePageZoom: cachePageZoom ?? this.cachePageZoom,
      keepPageZoom: keepPageZoom ?? this.keepPageZoom,
      disableScrollOnZoom: disableScrollOnZoom ?? this.disableScrollOnZoom,
      doubleTapZoom: doubleTapZoom ?? this.doubleTapZoom,
      tapSides: tapSides ?? this.tapSides,
      stripWidth: stripWidth ?? this.stripWidth,
      downloadNext: downloadNext ?? this.downloadNext,
      downloadAskAbove: downloadAskAbove ?? this.downloadAskAbove,
      loading: loading ?? this.loading,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'screenBrightness': screenBrightness,
      'readDirection': readDirection.toMap(),
      'initZoomState': initZoomState.toMap(),
      'cachePageZoom': cachePageZoom,
      'keepPageZoom': keepPageZoom,
      'disableScrollOnZoom': disableScrollOnZoom,
      'doubleTapZoom': doubleTapZoom,
      'tapSides': tapSides,
      'stripWidth': stripWidth,
      'downloadNext': downloadNext,
      'downloadAskAbove': downloadAskAbove,
      'loading': loading.toMap(),
    };
  }

  factory BookViewerSettingsModel.fromMap(Map<String, dynamic> map) {
    return BookViewerSettingsModel(
      screenBrightness: map['screenBrightness']?.toDouble(),
      readDirection: ReadDirection.fromMap(map['readDirection']),
      initZoomState: InitZoomState.fromMap(map['initZoomState']),
      cachePageZoom: map['cachePageZoom'] ?? false,
      keepPageZoom: map['keepPageZoom'] ?? true,
      disableScrollOnZoom: map['disableScrollOnZoom'] ?? false,
      doubleTapZoom: map['doubleTapZoom'] ?? false,
      tapSides: map['tapSides'] ?? false,
      stripWidth: map['stripWidth']?.toDouble() ?? 1,
      downloadNext: map['downloadNext'] ?? 3,
      downloadAskAbove: map['downloadAskAbove'] ?? 500,
      loading: BookLoadingLimits.fromMap(map['loading']),
    );
  }

  String toJson() => json.encode(toMap());

  factory BookViewerSettingsModel.fromJson(String source) => BookViewerSettingsModel.fromMap(json.decode(source));
}

final bookViewerSettingsProvider = StateNotifierProvider<BookViewerSettingsNotifier, BookViewerSettingsModel>((ref) {
  return BookViewerSettingsNotifier(ref);
});

class BookViewerSettingsNotifier extends StateNotifier<BookViewerSettingsModel> {
  BookViewerSettingsNotifier(this.ref) : super(BookViewerSettingsModel());

  final Ref ref;

  final Debouncer _debouncer = Debouncer(const Duration(seconds: 1));

  @override
  set state(BookViewerSettingsModel value) {
    _debouncer.run(() => ref.read(sharedUtilityProvider).bookViewSettings = value);
    super.state = value;
  }

  void setScreenBrightness(double? value) async {
    state = state.copyWith(
      screenBrightness: () => value,
    );
    if (state.screenBrightness != null) {
      ScreenBrightness().setApplicationScreenBrightness(state.screenBrightness!);
    } else {
      ScreenBrightness().resetApplicationScreenBrightness();
    }
  }

  void setSavedBrightness() {
    if (state.screenBrightness != null) {
      ScreenBrightness().setApplicationScreenBrightness(state.screenBrightness!);
    }
  }

  void update(BookViewerSettingsModel Function(BookViewerSettingsModel state) outgoing) => state = outgoing(state);
}
