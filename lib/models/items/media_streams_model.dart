import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' as dto;
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/track_label.dart';
import 'package:fladder/util/video_properties.dart';

class MediaStreamsModel {
  final int? versionStreamIndex;
  final int? defaultAudioStreamIndex;
  final int? defaultSubStreamIndex;
  final List<VersionStreamModel> versionStreams;
  MediaStreamsModel({
    this.versionStreamIndex,
    this.defaultAudioStreamIndex,
    this.defaultSubStreamIndex,
    required this.versionStreams,
  });

  VersionStreamModel? get currentVersionStream => versionStreams.elementAtOrNull(versionStreamIndex ?? 0);

  List<VideoStreamModel> get videoStreams => currentVersionStream?.videoStreams ?? [];
  List<AudioStreamModel> get audioStreams => currentVersionStream?.audioStreams ?? [];
  List<SubStreamModel> get subStreams => currentVersionStream?.subStreams ?? [];

  bool get isNull {
    return defaultAudioStreamIndex == null ||
        defaultSubStreamIndex == null ||
        audioStreams.isEmpty ||
        subStreams.isEmpty;
  }

  bool get isNotEmpty {
    return audioStreams.isNotEmpty && subStreams.isNotEmpty;
  }

  AudioStreamModel? get currentAudioStream {
    if (defaultAudioStreamIndex == -1 || defaultAudioStreamIndex == null) {
      return AudioStreamModel.no();
    }
    return audioStreams.firstWhereOrNull((element) => element.index == defaultAudioStreamIndex) ??
        audioStreams.firstOrNull;
  }

  SubStreamModel? get currentSubStream {
    if (defaultSubStreamIndex == -1 || defaultSubStreamIndex == null) {
      return SubStreamModel.no();
    }
    return subStreams.firstWhereOrNull((element) => element.index == defaultSubStreamIndex) ?? subStreams.firstOrNull;
  }

  DisplayProfile? get displayProfile {
    return DisplayProfile.fromVideoStreams(videoStreams);
  }

  Resolution? get resolution {
    return Resolution.fromVideoStream(videoStreams.firstOrNull);
  }

  String? get resolutionText {
    final stream = videoStreams.firstOrNull;
    if (stream == null) return null;
    return "${stream.width}x${stream.height}";
  }

  String? get mediaInfoTag => '${displayProfile?.value} ${resolution?.value}';

  Widget? audioIcon(BuildContext context, Function()? onTap) {
    final audioStream = audioStreams.firstWhereOrNull((element) => element.isDefault) ?? audioStreams.firstOrNull;
    if (audioStream == null) return null;
    return DefaultVideoInformationBox(onTap: onTap, child: Text(audioStream.title));
  }

  Widget subtitleIcon(BuildContext context, Function()? onTap) {
    return DefaultVideoInformationBox(
      onTap: onTap,
      child: Icon(subStreams.isNotEmpty ? Icons.subtitles_rounded : Icons.subtitles_off_outlined),
    );
  }

  static String? _cachedServerUrlRaw;
  static String? _cachedBasePrefix;

  static String? _fastBasePrefix(Ref ref) {
    final raw = ref.read(serverUrlProvider);
    if (raw == null || raw.isEmpty) return null;
    if (identical(raw, _cachedServerUrlRaw) || raw == _cachedServerUrlRaw) {
      return _cachedBasePrefix;
    }
    _cachedServerUrlRaw = raw;
    final parsed = tryParseServerBaseUri(raw);
    if (parsed == null || parsed.hasQuery || parsed.hasFragment) {
      return _cachedBasePrefix = null;
    }
    final segments = parsed.pathSegments.where((s) => s.isNotEmpty);
    final pathPrefix = segments.isEmpty ? '' : '/${segments.join('/')}';
    final authority = parsed.hasPort ? '${parsed.host}:${parsed.port}' : parsed.host;
    final userInfo = parsed.userInfo.isNotEmpty ? '${parsed.userInfo}@' : '';
    return _cachedBasePrefix = '${parsed.scheme}://$userInfo$authority$pathPrefix';
  }

  static MediaStreamsModel fromMediaStreamsList(List<dto.MediaSourceInfo>? mediaSource, Ref ref) {
    if (mediaSource == null || mediaSource.isEmpty) {
      return MediaStreamsModel(versionStreams: const []);
    }
    final basePrefix = _fastBasePrefix(ref);
    return MediaStreamsModel(
      defaultAudioStreamIndex: mediaSource.first.defaultAudioStreamIndex,
      defaultSubStreamIndex: mediaSource.first.defaultSubtitleStreamIndex,
      versionStreams: List<VersionStreamModel>.generate(mediaSource.length, (index) {
        final element = mediaSource[index];
        final streams = element.mediaStreams;
        final videoInternal = <VideoStreamModel>[];
        final videoExternal = <VideoStreamModel>[];
        final audioInternal = <AudioStreamModel>[];
        final audioExternal = <AudioStreamModel>[];
        final subInternal = <SubStreamModel>[];
        final subExternal = <SubStreamModel>[];

        if (streams != null) {
          for (var i = 0; i < streams.length; i++) {
            final s = streams[i];
            switch (s.type) {
              case dto.MediaStreamType.video:
                final model = VideoStreamModel.fromMediaStream(s);
                if (model.isExternal) {
                  videoExternal.add(model);
                } else {
                  videoInternal.add(model);
                }
              case dto.MediaStreamType.audio:
                final model = AudioStreamModel.fromMediaStream(s);
                if (model.isExternal) {
                  audioExternal.add(model);
                } else {
                  audioInternal.add(model);
                }
              case dto.MediaStreamType.subtitle:
                final model = SubStreamModel.fromMediaStream(s, ref, fastBasePrefix: basePrefix);
                if (model.isExternal) {
                  subExternal.add(model);
                } else {
                  subInternal.add(model);
                }
              default:
                break;
            }
          }
        }

        return VersionStreamModel(
          name: element.name ?? "",
          index: index,
          id: element.id,
          defaultAudioStreamIndex: element.defaultAudioStreamIndex,
          defaultSubStreamIndex: element.defaultSubtitleStreamIndex,
          videoStreams: videoExternal.isEmpty ? videoInternal : [...videoInternal, ...videoExternal],
          audioStreams: audioExternal.isEmpty ? audioInternal : [...audioInternal, ...audioExternal],
          subStreams: subExternal.isEmpty ? subInternal : [...subInternal, ...subExternal],
        );
      }),
    );
  }

  MediaStreamsModel copyWith({
    int? versionStreamIndex,
    int? defaultAudioStreamIndex,
    int? defaultSubStreamIndex,
    List<VersionStreamModel>? versionStreams,
  }) {
    final streamIndexChanged = versionStreamIndex != this.versionStreamIndex && versionStreamIndex != null;
    final currentVersionStreams = versionStreams ?? this.versionStreams;
    return MediaStreamsModel(
      versionStreamIndex: versionStreamIndex ?? this.versionStreamIndex,
      defaultAudioStreamIndex: streamIndexChanged
          ? currentVersionStreams.elementAtOrNull(versionStreamIndex)?.defaultAudioStreamIndex
          : defaultAudioStreamIndex ?? this.defaultAudioStreamIndex,
      defaultSubStreamIndex: streamIndexChanged
          ? currentVersionStreams.elementAtOrNull(versionStreamIndex)?.defaultSubStreamIndex
          : defaultSubStreamIndex ?? this.defaultSubStreamIndex,
      versionStreams: versionStreams ?? this.versionStreams,
    );
  }

  @override
  String toString() {
    return 'MediaStreamsModel(defaultAudioStreamIndex: $defaultAudioStreamIndex, defaultSubStreamIndex: $defaultSubStreamIndex, videoStreams: $videoStreams, audioStreams: $audioStreams, subStreams: $subStreams)';
  }
}

class StreamModel {
  final String name;
  final String codec;
  final bool isDefault;
  final bool isExternal;
  final int index;
  StreamModel({
    required this.name,
    required this.codec,
    required this.isDefault,
    required this.isExternal,
    required this.index,
  });
}

class AudioAndSubStreamModel extends StreamModel {
  final String language;
  final String displayTitle;
  AudioAndSubStreamModel({
    required this.displayTitle,
    required super.name,
    required super.codec,
    required super.isDefault,
    required super.isExternal,
    required super.index,
    required this.language,
  });
}

class VersionStreamModel {
  final String name;
  final int index;
  final String? id;
  final int? defaultAudioStreamIndex;
  final int? defaultSubStreamIndex;
  final List<VideoStreamModel> videoStreams;
  final List<AudioStreamModel> audioStreams;
  final List<SubStreamModel> subStreams;

  String get detailedResolutionLabel {
    final stream = videoStreams.firstOrNull;
    if (stream == null) return "Unknown";
    final resolution = Resolution.fromVideoStream(stream)?.value ?? "Unknown";
    final displayProfile = DisplayProfile.fromVideoStream(stream).value;
    return "$resolution $displayProfile";
  }

  VersionStreamModel({
    required this.name,
    required this.index,
    this.id,
    required this.defaultAudioStreamIndex,
    required this.defaultSubStreamIndex,
    required this.videoStreams,
    required this.audioStreams,
    required this.subStreams,
  });
}

class VideoStreamModel extends StreamModel {
  final int width;
  final int height;
  final int? bitRate;
  final double frameRate;
  final String? videoDoViTitle;
  final VideoRangeType? videoRangeType;
  VideoStreamModel({
    required super.name,
    required super.codec,
    required super.isDefault,
    required super.isExternal,
    required super.index,
    required this.videoDoViTitle,
    required this.videoRangeType,
    required this.bitRate,
    required this.width,
    required this.height,
    required this.frameRate,
  });

  factory VideoStreamModel.fromMediaStream(dto.MediaStream stream) {
    return VideoStreamModel(
      name: stream.title ?? "",
      isDefault: stream.isDefault ?? false,
      codec: stream.codec ?? "",
      videoDoViTitle: stream.videoDoViTitle,
      bitRate: stream.bitRate,
      videoRangeType: stream.videoRangeType,
      width: stream.width ?? 0,
      height: stream.height ?? 0,
      frameRate: stream.realFrameRate ?? 24,
      isExternal: stream.isExternal ?? false,
      index: stream.index ?? -1,
    );
  }
  String get prettyName {
    return "${Resolution.fromVideoStream(this)?.value} - ${DisplayProfile.fromVideoStream(this).value} - (${codec.toUpperCase()})";
  }

  @override
  String toString() {
    return 'VideoStreamModel(width: $width, height: $height, frameRate: $frameRate, videoDoViTitle: $videoDoViTitle, videoRangeType: $videoRangeType)';
  }
}

//Instead of using sortBy(a.isExternal etc..) this one seems to be more consistent for some reason
extension SortByExternalExtension<T extends StreamModel> on Iterable<T> {
  List<T> sortByExternal() {
    return [...where((element) => !element.isExternal), ...where((element) => element.isExternal)];
  }
}

class AudioStreamModel extends AudioAndSubStreamModel {
  final String channelLayout;
  final int? sampleRate;
  final int? channels;
  final int? bitRate;
  final int? bitDepth;
  final String? profile;
  final dto.AudioSpatialFormat? spatialFormat;

  AudioStreamModel({
    required super.displayTitle,
    required super.name,
    required super.codec,
    required super.isDefault,
    required super.isExternal,
    required super.index,
    required super.language,
    required this.channelLayout,
    required this.sampleRate,
    required this.channels,
    required this.bitRate,
    required this.bitDepth,
    required this.profile,
    required this.spatialFormat,
  });

  factory AudioStreamModel.fromMediaStream(dto.MediaStream stream) {
    return AudioStreamModel(
      displayTitle: stream.displayTitle ?? "",
      name: stream.title ?? "",
      isDefault: stream.isDefault ?? false,
      codec: stream.codec ?? "",
      language: stream.language ?? "Unknown",
      channelLayout: stream.channelLayout ?? "",
      sampleRate: stream.sampleRate,
      channels: stream.channels,
      bitRate: stream.bitRate,
      bitDepth: stream.bitDepth,
      profile: stream.profile,
      spatialFormat: stream.audioSpatialFormat,
      isExternal: stream.isExternal ?? false,
      index: stream.index ?? -1,
    );
  }

  /// "Japonais (par défaut)": language name only, codec and format stay in the technical info.
  String label(BuildContext context) {
    if (index == -1) {
      return context.localized.off;
    }
    return trackLabel(
      language: language,
      title: name,
      isDefault: isDefault,
      isForced: false,
      localeLanguage: Localizations.localeOf(context).languageCode,
      words: context.trackLabelWords,
    );
  }

  String get title =>
      [name, language, codec, channelLayout].nonNulls.where((element) => element.isNotEmpty).join(' - ');

  String get shortTitle {
    final parts = [language, channelLayout].nonNulls.where((element) => element.isNotEmpty).toList();
    if (parts.isEmpty) {
      return displayTitle;
    } else {
      return parts.nonNulls.where((element) => element.isNotEmpty).join(' - ').toUpperCase();
    }
  }

  AudioStreamModel.no({
    super.name = 'Off',
    super.displayTitle = 'Off',
    super.language = '',
    super.codec = '',
    this.channelLayout = '',
    this.sampleRate,
    this.channels,
    this.bitRate,
    this.bitDepth,
    this.profile,
    this.spatialFormat,
    super.isDefault = false,
    super.isExternal = false,
    super.index = -1,
  });
}

class SubStreamModel extends AudioAndSubStreamModel {
  String id;
  String title;
  String? url;
  bool supportsExternalStream;
  final bool isForced;
  SubStreamModel({
    required super.name,
    required this.id,
    required this.title,
    required super.displayTitle,
    required super.language,
    this.url,
    required super.codec,
    required super.isDefault,
    required super.isExternal,
    required super.index,
    this.supportsExternalStream = false,
    this.isForced = false,
  });

  SubStreamModel.no({
    super.name = 'Off',
    this.id = 'Off',
    this.title = 'Off',
    super.displayTitle = 'Off',
    super.language = '',
    this.url = '',
    super.codec = '',
    super.isDefault = false,
    super.isExternal = false,
    super.index = -1,
    this.supportsExternalStream = false,
    this.isForced = false,
  });

  /// "Français, passages traduits seulement": language name only, codec and format stay in the technical info.
  String label(BuildContext context) {
    if (index == -1) {
      return context.localized.subtitlesOff;
    }
    return trackLabel(
      language: language,
      title: title,
      isDefault: isDefault,
      isForced: isForced,
      localeLanguage: Localizations.localeOf(context).languageCode,
      words: context.trackLabelWords,
    );
  }

  String get shortTitle {
    final parts = [language].nonNulls.where((element) => element.isNotEmpty).toList();
    if (parts.isEmpty) {
      return displayTitle;
    } else {
      return parts.nonNulls.where((element) => element.isNotEmpty).join(' - ').toUpperCase();
    }
  }

  factory SubStreamModel.fromMediaStream(dto.MediaStream stream, Ref ref, {String? fastBasePrefix}) {
    final deliveryUrl = stream.deliveryUrl;
    String? subStreamUrl;
    if (deliveryUrl != null && deliveryUrl.isNotEmpty) {
      if (fastBasePrefix != null && deliveryUrl.startsWith('/') && !deliveryUrl.startsWith('//')) {
        final qIdx = deliveryUrl.indexOf('?');
        final pathPart = qIdx >= 0 ? deliveryUrl.substring(0, qIdx) : deliveryUrl;
        final queryPart = qIdx >= 0 ? deliveryUrl.substring(qIdx) : '';
        final rewrittenPath = pathPart.contains('.vtt') ? pathPart.replaceAll('.vtt', '.srt') : pathPart;
        subStreamUrl = '$fastBasePrefix$rewrittenPath$queryPart';
      } else {
        final deliveryUri = Uri.tryParse(deliveryUrl);
        final relativeSrtUrl = deliveryUri?.replace(path: deliveryUri.path.replaceAll('.vtt', '.srt')).toString();
        subStreamUrl = relativeSrtUrl == null ? null : buildServerUrl(ref, relativeUrl: relativeSrtUrl);
      }
    }

    return SubStreamModel(
      name: stream.title ?? "",
      title: stream.title ?? "",
      displayTitle: stream.displayTitle ?? "",
      language: stream.language ?? "Unknown",
      isDefault: stream.isDefault ?? false,
      codec: stream.codec ?? "",
      // The same track gets the same id each time the item is fetched: the player finds the picked subtitle by it.
      id: '${stream.index}_${stream.codec}_${stream.language}_${stream.title}',
      supportsExternalStream: stream.supportsExternalStream ?? false,
      url: subStreamUrl,
      isExternal: stream.isExternal ?? false,
      index: stream.index ?? -1,
      isForced: stream.isForced ?? false,
    );
  }

  /// The server's WebVTT conversion of this subtitle: [url]'s `/Stream.<ext>` (ass, ssa, srt, subrip, vtt, or the
  /// `.srt` that `fromMediaStream` rewrites for media_kit) asked for as `/Stream.vtt`, query kept. The TV backends
  /// parse WebVTT themselves.
  String? get vttUrl {
    final uri = Uri.tryParse(url ?? '');
    final match = uri == null ? null : _streamExtension.firstMatch(uri.path);
    if (match == null) {
      return url;
    }
    return uri!.replace(path: '${uri.path.substring(0, match.start)}/Stream.vtt').toString();
  }

  static final _streamExtension = RegExp(r'/Stream\.[A-Za-z0-9]+$');

  SubStreamModel copyWith({
    String? name,
    String? id,
    String? title,
    String? displayTitle,
    String? language,
    ValueGetter<String?>? url,
    String? codec,
    bool? isDefault,
    bool? isExternal,
    int? index,
    bool? supportsExternalStream,
    bool? isForced,
  }) {
    return SubStreamModel(
      name: name ?? this.name,
      id: id ?? this.id,
      title: title ?? this.title,
      displayTitle: displayTitle ?? this.displayTitle,
      language: language ?? this.language,
      url: url != null ? url() : this.url,
      supportsExternalStream: supportsExternalStream ?? this.supportsExternalStream,
      codec: codec ?? this.codec,
      isDefault: isDefault ?? this.isDefault,
      isExternal: isExternal ?? this.isExternal,
      index: index ?? this.index,
      isForced: isForced ?? this.isForced,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'id': id,
      'title': title,
      'displayTitle': displayTitle,
      'language': language,
      'url': url,
      'supportsExternalStream': supportsExternalStream,
      'codec': codec,
      'isExternal': isExternal,
      'isDefault': isDefault,
      'index': index,
      'isForced': isForced,
    };
  }

  factory SubStreamModel.fromMap(Map<String, dynamic> map) {
    return SubStreamModel(
      name: map['name'] ?? '',
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      displayTitle: map['displayTitle'] ?? '',
      language: map['language'] ?? '',
      url: map['url'],
      supportsExternalStream: map['supportsExternalStream'] ?? false,
      codec: map['codec'] ?? '',
      isDefault: map['isDefault'] ?? false,
      isExternal: map['isExternal'] ?? false,
      index: map['index'] ?? -1,
      isForced: map['isForced'] ?? false,
    );
  }

  String toJson() => json.encode(toMap());

  factory SubStreamModel.fromJson(String source) => SubStreamModel.fromMap(json.decode(source));

  @override
  String toString() {
    return 'SubFile(title: $title, displayTitle: $displayTitle, language: $language, url: $url, isExternal: $isExternal)';
  }
}

extension TrackLabelWordsContext on BuildContext {
  TrackLabelWords get trackLabelWords =>
      (unknown: localized.unknown, defaultSuffix: localized.trackDefaultSuffix, forcedOnly: localized.trackForcedOnly);
}
