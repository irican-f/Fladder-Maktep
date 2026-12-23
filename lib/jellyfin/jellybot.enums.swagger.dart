// coverage:ignore-file
// ignore_for_file: type=lint

import 'package:json_annotation/json_annotation.dart';
import 'package:collection/collection.dart';

enum MediaCategory {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue(0)
  movie(0),
  @JsonValue(1)
  show(1),
  @JsonValue(2)
  anime(2),
  @JsonValue(3)
  none(3),
  @JsonValue(4)
  book(4);

  final int? value;

  const MediaCategory(this.value);
}

enum CreationOrigin {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue(0)
  discord(0),
  @JsonValue(1)
  jellyfin(1);

  final int? value;

  const CreationOrigin(this.value);
}

enum MediaServerType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue(0)
  plex(0),
  @JsonValue(1)
  jellyfin(1);

  final int? value;

  const MediaServerType(this.value);
}

enum LiveTvChannelCategory {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue(0)
  general(0),
  @JsonValue(1)
  sports(1),
  @JsonValue(2)
  cinema(2),
  @JsonValue(3)
  kids(3),
  @JsonValue(4)
  documentary(4),
  @JsonValue(5)
  music(5),
  @JsonValue(6)
  news(6),
  @JsonValue(7)
  other(7),
  @JsonValue(8)
  entertainment(8);

  final int? value;

  const LiveTvChannelCategory(this.value);
}

enum MediaQuality {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue(0)
  unknown(0),
  @JsonValue(1)
  sd(1),
  @JsonValue(2)
  hd(2),
  @JsonValue(3)
  fullhd(3),
  @JsonValue(4)
  ultrahd(4);

  final int? value;

  const MediaQuality(this.value);
}

enum CrawlStatus {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue(0)
  scheduled(0),
  @JsonValue(1)
  crawling(1),
  @JsonValue(2)
  crawled(2),
  @JsonValue(3)
  downloading(3),
  @JsonValue(4)
  downloaded(4),
  @JsonValue(5)
  error(5),
  @JsonValue(6)
  cancelled(6),
  @JsonValue(50)
  crawlerreturnednolinks(50),
  @JsonValue(51)
  crawlerreturnedemptylinks(51),
  @JsonValue(52)
  deadlinks(52),
  @JsonValue(53)
  hostunavailable(53),
  @JsonValue(60)
  networkerror(60);

  final int? value;

  const CrawlStatus(this.value);
}

enum ReadyNotificationKind {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('Movie')
  movie('Movie'),
  @JsonValue('SeasonComplete')
  seasoncomplete('SeasonComplete'),
  @JsonValue('NewEpisodes')
  newepisodes('NewEpisodes'),
  @JsonValue('NewBooks')
  newbooks('NewBooks');

  final String? value;

  const ReadyNotificationKind(this.value);
}

enum CrawlErrorReason2 {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('Unknown')
  unknown('Unknown'),
  @JsonValue('SchedulingFailed')
  schedulingfailed('SchedulingFailed'),
  @JsonValue('ExtractionFailed')
  extractionfailed('ExtractionFailed'),
  @JsonValue('DownloadFailed')
  downloadfailed('DownloadFailed'),
  @JsonValue('NoUsableLinks')
  nousablelinks('NoUsableLinks'),
  @JsonValue('AllLinksDead')
  alllinksdead('AllLinksDead'),
  @JsonValue('RepeatedFailures')
  repeatedfailures('RepeatedFailures');

  final String? value;

  const CrawlErrorReason2(this.value);
}

enum AdditionState {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('waiting')
  waiting('waiting'),
  @JsonValue('downloading')
  downloading('downloading'),
  @JsonValue('ready')
  ready('ready'),
  @JsonValue('problem')
  problem('problem');

  final String? value;

  const AdditionState(this.value);
}

enum AddTitleType {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('movie')
  movie('movie'),
  @JsonValue('series')
  series('series'),
  @JsonValue('anime')
  anime('anime'),
  @JsonValue('book')
  book('book');

  final String? value;

  const AddTitleType(this.value);
}

enum AddBookOutcome {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue('added')
  added('added'),
  @JsonValue('alreadyFollowed')
  alreadyfollowed('alreadyFollowed'),
  @JsonValue('failed')
  failed('failed');

  final String? value;

  const AddBookOutcome(this.value);
}

enum BookListing {
  @JsonValue(null)
  swaggerGeneratedUnknown(null),

  @JsonValue(0)
  tomes(0),
  @JsonValue(1)
  chapters(1),
  @JsonValue(2)
  packs(2);

  final int? value;

  const BookListing(this.value);
}
