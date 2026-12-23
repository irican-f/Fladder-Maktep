import 'package:dart_mappable/dart_mappable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/models/books/epub_position.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/items/watched_state.dart';
import 'package:fladder/util/books/book_labels.dart';

part 'book_model.mapper.dart';

@MappableClass()
class BookModel extends ItemBaseModel with BookModelMappable {
  final String? parentName;

  /// Server path of the file; null when the item was loaded without [ItemFields.path].
  final String? path;
  final List<ItemBaseModel> items;
  BookModel({
    this.items = const [],
    required this.parentName,
    this.path,
    required super.name,
    required super.id,
    required super.overview,
    required super.parentId,
    required super.playlistId,
    required super.images,
    required super.childCount,
    required super.primaryRatio,
    required super.userData,
    super.jellyType,
    required super.canDownload,
    required super.canDelete,
  });

  @override
  String? get subText => parentName;

  @override
  String? detailedName(AppLocalizations l10n) => "$name ${parentName != null ? "\n ($parentName)" : ""} ";

  /// The book's own page lists the whole series; the parent is a plain folder with no page of its own.
  @override
  ItemBaseModel get parentBaseModel => this;

  @override
  String displayTitle(AppLocalizations l10n) => seriesUnitTitle(l10n);

  bool get _hasSeriesAndUnit => seriesName != null && unit.kind != BookUnitKind.unnumbered;

  @override
  String tileTitle(AppLocalizations l10n) => _hasSeriesAndUnit ? seriesName! : displayTitle(l10n);

  /// The number on its own line: "One Piece · Chapitre 1096" loses it on a tile.
  @override
  String? tileSubText(AppLocalizations l10n) => _hasSeriesAndUnit ? unitTitle(l10n) : subText;

  @override
  String windowTitle(AppLocalizations l10n) => displayTitle(l10n);

  @override
  /// The readers download the file: the server says whether this account may.
  bool get playAble => canDownload != false;

  @override
  bool get syncAble => playAble;

  BookFormat? get format => BookFormat.fromPath(path);

  /// From the file name: Jellyfin names the only book of a folder after the folder, so the item name can lie.
  BookUnit get unit => BookUnit.fromPath(path ?? name);

  /// Chapters of this tome, when known.
  ChapterRanges? get chapterRanges => ChapterRanges.fromTags(overview.tags);

  /// Read stays read: a reader opened on a finished book must report nothing to Jellyfin.
  bool get isReread => userData.played;

  /// EPUB only, 0 to 1.
  double get epubFraction => EpubPosition.fromTicks(userData.playbackPositionTicks);

  int get currentPage => userData.playbackPositionTicks ~/ 10000;

  @override
  String playText(AppLocalizations l10n) => l10n.read(displayTitle(l10n));

  @override
  double get progress => userData.progress != 0 ? 100 : 0;

  @override
  WatchedState watchedState(AppLocalizations l10n) => userData.played == true
      ? const Played()
      : userData.progress != 0
      ? PartiallyPlayed(positionLabel(l10n))
      : const Unplayed();

  @override
  String playButtonLabel(AppLocalizations l10n) => progress != 0
      ? (format == BookFormat.epub ? l10n.bookContinueAt(positionLabel(l10n)) : l10n.continuePage(currentPage))
      : userData.played == true
      ? l10n.bookRestart
      : l10n.read(displayTitle(l10n));

  factory BookModel.fromBaseDto(BaseItemDto item, Ref? ref) {
    return BookModel(
      name: item.name ?? "",
      id: item.id ?? "",
      parentName: item.seriesName ?? item.seasonName,
      path: item.path,
      childCount: item.childCount,
      overview: OverviewModel.fromBaseItemDto(item, ref),
      userData: UserData.fromDto(item.userData),
      parentId: item.parentId,
      playlistId: item.playlistItemId,
      images: ref != null ? ImagesData.fromBaseItem(item, ref) : null,
      canDelete: item.canDelete,
      canDownload: item.canDownload,
      primaryRatio: item.primaryImageAspectRatio,
    );
  }
}
