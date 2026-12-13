import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/profiles/web_profile.dart';

/// Samsung Tizen 2021+ through AVPlay. Formats the emulator can't decode stay listed: unverified until tested on a
/// real TV. Text subtitles all arrive as external WebVTT; image subtitles are burned in.
final DeviceProfile tizenProfile = DeviceProfile(
  maxStreamingBitrate: 120000000,
  maxStaticBitrate: 120000000,
  musicStreamingTranscodingBitrate: 384000,
  directPlayProfiles: [
    const DirectPlayProfile(
      container: 'mkv,mp4,m4v,ts,mov,webm',
      type: DlnaProfileType.video,
      videoCodec: 'h264,hevc,av1,vp9',
      audioCodec: 'aac,ac3,eac3,mp3,opus,pcm_s16le,pcm_s24le',
    ),
    const DirectPlayProfile(
      container: 'hls',
      type: DlnaProfileType.video,
      videoCodec: 'h264,hevc',
      audioCodec: 'aac,ac3,eac3',
    ),
    ...?webProfile.directPlayProfiles?.where((profile) => profile.type == DlnaProfileType.audio),
  ],
  transcodingProfiles: [
    ...?webProfile.transcodingProfiles?.where((profile) => profile.type == DlnaProfileType.audio),
    const TranscodingProfile(
      container: 'ts',
      type: DlnaProfileType.video,
      videoCodec: 'h264,hevc',
      audioCodec: 'aac,ac3,eac3',
      context: EncodingContext.streaming,
      protocol: MediaStreamProtocol.hls,
      maxAudioChannels: '6',
      minSegments: 1,
      breakOnNonKeyFrames: true,
    ),
  ],
  containerProfiles: const [],
  subtitleProfiles: externalTextSubtitleProfiles,
);
