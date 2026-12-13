import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/settings/subtitle_settings_model.dart';
import 'package:fladder/util/subtitle_position_calculator.dart';
import 'package:fladder/util/vtt_parser.dart';

/// Text subtitles drawn in Flutter for the players that can't render the server's external subtitles themselves (the
/// TV backends, LibMPV on web): the selected track is fetched as WebVTT (`SubStreamModel.vttUrl`, converted by the
/// server), and [widget] shows its cues with the app's subtitle styling, offset and settings.
class VttSubtitleTrack {
  VttSubtitleTrack(this.logTag);

  /// Prefix for log lines, the owning player's name.
  final String logTag;

  final ValueNotifier<List<VttCue>> _cues = ValueNotifier(const []);
  final ValueNotifier<Duration> _offset = ValueNotifier(Duration.zero);
  final ValueNotifier<SubtitleSettingsModel> _settings = ValueNotifier(const SubtitleSettingsModel());
  int _request = 0;

  /// Drops the current cues (and any download still running); [resetOffset] also forgets the shift, for a new video.
  void clear({bool resetOffset = false}) {
    _request++;
    _cues.value = const [];
    if (resetOffset) {
      _offset.value = Duration.zero;
    }
  }

  /// Replaces the cues with the WebVTT file at [url]; a newer [load] or [clear] wins over a slow download.
  Future<void> load(String url) async {
    final request = ++_request;
    _cues.value = const [];
    try {
      final response = await http.get(Uri.parse(url));
      if (request != _request) {
        return;
      }
      if (response.statusCode != 200) {
        log('$logTag: subtitle returned ${response.statusCode}');
        return;
      }
      // Decode the bytes: without a charset in the response, `body` would read UTF-8 as Latin-1.
      _cues.value = parseVtt(utf8.decode(response.bodyBytes, allowMalformed: true));
    } catch (error) {
      log('$logTag: subtitle failed: $error');
    }
  }

  void shift(Duration offset) => _offset.value += offset;

  void applySettings(SubtitleSettingsModel settings) => _settings.value = settings;

  Widget widget({required Stream<Duration> positionStream, bool showOverlay = false, GlobalKey? controlsKey}) =>
      ListenableBuilder(
        listenable: Listenable.merge([_cues, _offset, _settings]),
        builder: (context, _) => VttSubtitles(
          cues: _cues.value,
          positionStream: positionStream,
          settings: _settings.value,
          offset: _offset.value,
          showOverlay: showOverlay,
          controlsKey: controlsKey,
        ),
      );
}

/// Shows the WebVTT cue for the current position with the app's subtitle styling. Mirrors LibMPV's native subtitle
/// overlay.
class VttSubtitles extends StatefulWidget {
  const VttSubtitles({
    required this.cues,
    required this.positionStream,
    required this.settings,
    this.offset = Duration.zero,
    this.showOverlay = false,
    this.controlsKey,
    super.key,
  });

  final List<VttCue> cues;
  final Stream<Duration> positionStream;
  final SubtitleSettingsModel settings;

  /// Added to the player position before looking up the cue; positive shows subtitles later.
  final Duration offset;
  final bool showOverlay;
  final GlobalKey? controlsKey;

  @override
  State<VttSubtitles> createState() => _VttSubtitlesState();
}

class _VttSubtitlesState extends State<VttSubtitles> {
  StreamSubscription<Duration>? _subscription;
  Duration _position = Duration.zero;
  String _text = '';
  double? _menuHeight;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(VttSubtitles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.positionStream != widget.positionStream) {
      _subscribe();
    }
    if (oldWidget.cues != widget.cues || oldWidget.offset != widget.offset) {
      _text = vttTextAt(widget.cues, _position - widget.offset);
    }
  }

  void _subscribe() {
    _subscription?.cancel();
    _subscription = widget.positionStream.listen((position) {
      _position = position;
      final text = vttTextAt(widget.cues, position - widget.offset);
      if (mounted && text != _text) {
        setState(() => _text = text);
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _measureMenuHeight();
    if (_text.isEmpty) {
      return const SizedBox.shrink();
    }
    final offset = SubtitlePositionCalculator.calculateOffset(
      settings: widget.settings,
      showOverlay: widget.showOverlay,
      screenHeight: MediaQuery.sizeOf(context).height,
      menuHeight: _menuHeight,
    );
    return SubtitleText(subModel: widget.settings, padding: MediaQuery.paddingOf(context), offset: offset, text: _text);
  }

  void _measureMenuHeight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.controlsKey == null) {
        return;
      }
      final renderBox = widget.controlsKey?.currentContext?.findRenderObject() as RenderBox?;
      final height = renderBox?.size.height;
      if (height != null && height != _menuHeight) {
        setState(() => _menuHeight = height);
      }
    });
  }
}
