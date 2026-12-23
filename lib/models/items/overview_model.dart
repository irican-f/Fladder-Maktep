import 'package:dart_mappable/dart_mappable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/items/chapters_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/trick_play_model.dart';
import 'package:fladder/util/duration_extensions.dart';

part 'overview_model.mapper.dart';

@MappableClass()
class OverviewModel with OverviewModelMappable {
  final Duration? runTime;
  final String summary;
  final int? yearAired;
  final DateTime? dateAdded;
  final String? parentalRating;
  final int? productionYear;
  final double? criticRating;
  final double? communityRating;
  final Map<String, TrickPlayModel>? trickPlayInfo;
  final List<Chapter>? chapters;
  final List<ExternalUrls>? externalUrls;
  final List<Studio> studios;
  final List<String> genres;
  final List<GenreItems> genreItems;
  final List<String> tags;
  final List<Person> people;
  final String? seerrUrl;
  const OverviewModel({
    this.runTime,
    this.summary = "",
    this.yearAired,
    this.dateAdded,
    this.parentalRating,
    this.productionYear,
    this.criticRating,
    this.communityRating,
    this.trickPlayInfo,
    this.chapters,
    this.externalUrls,
    this.studios = const [],
    this.genres = const [],
    this.genreItems = const [],
    this.tags = const [],
    this.people = const [],
    this.seerrUrl,
  });

  List<Person> get directors {
    return people.where((element) => element.type == PersonKind.director).toList();
  }

  List<Person> get writers {
    return people.where((element) => element.type == PersonKind.writer).toList();
  }

  factory OverviewModel.fromBaseItemDto(BaseItemDto item, Ref? ref) {
    final trickPlayItem = item.trickplay;
    final dtoChapters = item.chapters;
    final dtoStudios = item.studios;
    final dtoGenreItems = item.genreItems;
    final dtoExternalUrls = item.externalUrls;
    final dtoPeople = item.people;
    return OverviewModel(
      runTime: item.runTimeDuration,
      yearAired: item.productionYear,
      parentalRating: item.officialRating,
      summary: item.overview ?? "",
      genres: item.genres ?? const [],
      criticRating: item.criticRating,
      communityRating: item.communityRating,
      tags: item.tags ?? const [],
      dateAdded: item.dateCreated,
      trickPlayInfo:
          trickPlayItem != null && trickPlayItem.isNotEmpty ? TrickPlayModel.toTrickPlayMap(trickPlayItem) : null,
      chapters: (ref != null && item.id != null)
          ? (dtoChapters != null && dtoChapters.isNotEmpty ? Chapter.chaptersFromInfo(item.id!, dtoChapters, ref) : const [])
          : null,
      studios: dtoStudios != null && dtoStudios.isNotEmpty
          ? [for (final e in dtoStudios) Studio(id: e.id ?? "", name: e.name ?? "")]
          : const [],
      genreItems: dtoGenreItems != null && dtoGenreItems.isNotEmpty
          ? [for (final e in dtoGenreItems) GenreItems(id: e.id ?? "", name: e.name ?? "")]
          : const [],
      externalUrls: dtoExternalUrls != null && dtoExternalUrls.isNotEmpty
          ? ExternalUrls.fromDto(dtoExternalUrls)
          : const [],
      people: ref != null && dtoPeople != null && dtoPeople.isNotEmpty
          ? Person.peopleFromDto(dtoPeople, ref)
          : const <Person>[],
    );
  }
}
