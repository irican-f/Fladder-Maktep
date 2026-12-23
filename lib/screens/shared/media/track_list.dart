import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/items/audio_model.dart';
import 'package:fladder/providers/sync/sync_provider_helpers.dart';
import 'package:fladder/screens/syncing/sync_button.dart';
import 'package:fladder/theme.dart';
import 'package:fladder/util/duration_extensions.dart';
import 'package:fladder/util/fladder_image.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/item_base_model/item_base_model_extensions.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/clickable_text.dart';
import 'package:fladder/widgets/shared/ensure_visible.dart';
import 'package:fladder/widgets/shared/item_actions.dart';
import 'package:fladder/widgets/shared/modal_bottom_sheet.dart';

typedef TrackTapCallback = void Function(AudioModel track);
typedef TrackArtistTapCallback = void Function(AudioModel track);
typedef TrackSecondaryTapCallback = void Function(AudioModel track, TapDownDetails details);

class TrackList extends ConsumerStatefulWidget {
  final String? title;
  final bool enableSorting;
  final bool showHeader;
  final bool showDiscSplit;
  final List<AudioModel> tracks;
  final int? maxTracks;
  final bool showAlbum;
  final bool showSyncStatus;
  final Function(AudioModel track)? onTrackPlayTap;
  final Function(AudioModel track)? onTrackTap;
  final Function(AudioModel track)? onTrackArtistTap;
  final Function(AudioModel track, TapDownDetails details)? onTrackSecondaryTap;
  final Function(List<AudioModel> selected)? onPlaySelected;
  final Function(List<AudioModel> selected)? onAddToQueueSelected;
  final EdgeInsets? padding;

  const TrackList({
    this.title,
    this.enableSorting = true,
    this.showHeader = true,
    this.showDiscSplit = false,
    required this.tracks,
    this.maxTracks,
    this.showAlbum = true,
    this.showSyncStatus = false,
    this.onTrackPlayTap,
    this.onTrackTap,
    this.onTrackArtistTap,
    this.onTrackSecondaryTap,
    this.onPlaySelected,
    this.onAddToQueueSelected,
    this.padding,
    super.key,
  });

  @override
  ConsumerState<TrackList> createState() => _TrackListState();
}

const double _trackCellSpacing = 16;

enum _TrackSortColumn { position, title, album, plays, duration }

enum _TrackColumn {
  position(label: '#', width: 45, sortable: false, sortColumn: _TrackSortColumn.position, align: TextAlign.center),
  title(label: 'Title', flex: 4, sortable: true, sortColumn: _TrackSortColumn.title),
  album(label: 'Album', flex: 3, sortable: true, sortColumn: _TrackSortColumn.album),
  plays(label: 'Plays', width: 90, sortable: true, sortColumn: _TrackSortColumn.plays, align: TextAlign.end),
  duration(label: 'Duration', width: 80, sortable: true, sortColumn: _TrackSortColumn.duration, align: TextAlign.end),
  sync(label: '', width: 40, sortable: false),
  action(label: '', width: 40, sortable: false);

  final String label;
  final int? flex;
  final double? width;
  final bool sortable;
  final _TrackSortColumn? sortColumn;
  final TextAlign align;

  const _TrackColumn({
    required this.label,
    this.flex,
    this.width,
    required this.sortable,
    this.sortColumn,
    this.align = TextAlign.start,
  });
}

class _TrackListState extends ConsumerState<TrackList> {
  _TrackSortColumn? _sortColumn;
  bool _ascending = true;
  final Set<String> _selectedTrackIds = {};
  int? _lastSelectedIndex;

  bool get _selectionEnabled => widget.onPlaySelected != null || widget.onAddToQueueSelected != null;

  void _handleTrackTap(AudioModel track, int index) {
    final isShift = HardwareKeyboard.instance.isShiftPressed;
    final isCtrl = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed;

    setState(() {
      if (isShift && _lastSelectedIndex != null) {
        final tracks = _sortedTracks();
        final from = _lastSelectedIndex! < index ? _lastSelectedIndex! : index;
        final to = _lastSelectedIndex! > index ? _lastSelectedIndex! : index;
        for (var i = from; i <= to; i++) {
          _selectedTrackIds.add(tracks[i].id);
        }
      } else if (isCtrl) {
        if (_selectedTrackIds.contains(track.id)) {
          _selectedTrackIds.remove(track.id);
        } else {
          _selectedTrackIds.add(track.id);
        }
        _lastSelectedIndex = index;
      } else {
        _selectedTrackIds.clear();
        _selectedTrackIds.add(track.id);
        _lastSelectedIndex = index;
      }
    });
  }

  List<AudioModel> get _selectedTracks {
    final sorted = _sortedTracks();
    return sorted.where((t) => _selectedTrackIds.contains(t.id)).toList();
  }

  List<ItemAction> _buildTrackActions(BuildContext context, AudioModel track) {
    final overrideWithSelection =
        _selectionEnabled && _selectedTrackIds.isNotEmpty && _selectedTrackIds.contains(track.id);
    final baseActions = track.generateActions(
      context,
      ref,
      exclude: overrideWithSelection ? {ItemActions.play, ItemActions.addToQueue} : const {},
    );

    if (!overrideWithSelection) {
      return baseActions;
    }

    final selectedTracks = _selectedTracks;
    return [
      ItemActionButton(
        action: () => widget.onPlaySelected?.call(selectedTracks),
        icon: const Icon(IconsaxPlusLinear.play),
        label: Text(context.localized.playLabel),
      ),
      ItemActionButton(
        action: () => widget.onAddToQueueSelected?.call(selectedTracks),
        icon: const Icon(IconsaxPlusLinear.music_playlist),
        label: Text(context.localized.addToQueue),
      ),
      ...baseActions,
    ];
  }

  void _toggleSort(_TrackSortColumn column) {
    setState(() {
      if (_sortColumn == column) {
        _ascending = !_ascending;
      } else {
        _sortColumn = column;
        _ascending = true;
      }
    });
  }

  List<AudioModel> _sortedTracks() {
    final sorted = [...widget.tracks];

    if (_sortColumn == null) {
      return widget.maxTracks != null ? sorted.take(widget.maxTracks!).toList() : sorted;
    }

    sorted.sort((a, b) {
      int result;
      switch (_sortColumn!) {
        case _TrackSortColumn.position:
          result = (a.trackNumber ?? 0).compareTo(b.trackNumber ?? 0);
          break;
        case _TrackSortColumn.title:
          result = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          break;
        case _TrackSortColumn.album:
          result = (a.album ?? '').toLowerCase().compareTo((b.album ?? '').toLowerCase());
          break;
        case _TrackSortColumn.plays:
          result = a.userData.playCount.compareTo(b.userData.playCount);
          break;
        case _TrackSortColumn.duration:
          result = (a.overview.runTime?.inSeconds ?? 0).compareTo(b.overview.runTime?.inSeconds ?? 0);
          break;
      }
      return _ascending ? result : -result;
    });

    return widget.maxTracks != null ? sorted.take(widget.maxTracks!).toList() : sorted;
  }

  Widget _buildHeaderLabel(BuildContext context, _TrackColumn column) {
    final active = column.sortable && _sortColumn == column.sortColumn;
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.bold,
        );

    if (!column.sortable) {
      return Align(
        alignment: switch (column.align) {
          TextAlign.center => Alignment.center,
          TextAlign.end => Alignment.centerRight,
          _ => Alignment.centerLeft,
        },
        child: Text(column.label, style: style, textAlign: column.align),
      );
    }

    return TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 2),
        minimumSize: const Size(0, 0),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: widget.enableSorting
          ? () {
              if (column.sortColumn != null) {
                _toggleSort(column.sortColumn!);
              }
            }
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: switch (column.align) {
          TextAlign.center => MainAxisAlignment.center,
          TextAlign.end => MainAxisAlignment.end,
          _ => MainAxisAlignment.start,
        },
        spacing: 4,
        children: [
          Flexible(
            child: Text(
              column.label,
              style: style,
              textAlign: column.align,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          if (active && widget.enableSorting) ...[
            Icon(
              _ascending ? IconsaxPlusLinear.arrow_up : IconsaxPlusLinear.arrow_down,
              size: 14,
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleTracks = _sortedTracks();
    if (visibleTracks.isEmpty) {
      return const SizedBox.shrink();
    }

    // Hoist disc check out of the track loop (O(N) once instead of O(N^2)).
    bool containsMultipleDiscs = false;
    if (widget.showDiscSplit) {
      int? firstDisc;
      for (var i = 0; i < visibleTracks.length; i++) {
        final d = visibleTracks[i].discNumber;
        if (firstDisc == null) {
          firstDisc = d;
        } else if (d != firstDisc) {
          containsMultipleDiscs = true;
          break;
        }
      }
    }

    return Padding(
      padding: widget.padding ?? const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compactLayout = constraints.maxWidth < 550;
          final phoneSize = constraints.maxWidth < 450;
          return Column(
            spacing: 8,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.title?.isNotEmpty == true)
                Text(widget.title!, style: Theme.of(context).textTheme.titleLarge),
              if (widget.showHeader) _buildHeaderWidget(context, compactLayout: compactLayout, phoneSize: phoneSize),
              for (var index = 0; index < visibleTracks.length; index++)
                () {
                  final track = visibleTracks[index];
                  final previousTrackDisk = index > 0 ? visibleTracks[index - 1].discNumber : null;
                  return _TrackListItem(
                    key: ValueKey(track.id),
                    index: widget.showAlbum ? index + 1 : track.trackNumber ?? index + 1,
                    track: track,
                    actionsBuilder: () => _buildTrackActions(context, track),
                    onTap: _selectionEnabled ? (_) => _handleTrackTap(track, index) : widget.onTrackTap,
                    onTrackPlayTap: widget.onTrackPlayTap,
                    onArtistTap: widget.onTrackArtistTap,
                    onSecondaryTap: widget.onTrackSecondaryTap,
                    showAlbum: widget.showAlbum,
                    compactLayout: compactLayout,
                    phoneSize: phoneSize,
                    showDiscSplit: widget.showDiscSplit &&
                            containsMultipleDiscs &&
                            track.discNumber != null &&
                            track.discNumber != previousTrackDisk
                        ? track.discNumber
                        : null,
                    showSyncStatus: widget.showSyncStatus,
                    isSelected: _selectionEnabled && _selectedTrackIds.contains(track.id),
                  );
                }(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeaderWidget(BuildContext context, {required bool compactLayout, required bool phoneSize}) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12).add(const EdgeInsets.only(left: 4, right: 16)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: _TrackColumn.position.width,
              child: _buildHeaderLabel(context, _TrackColumn.position),
            ),
            const SizedBox(width: _trackCellSpacing),
            Expanded(flex: _TrackColumn.title.flex!, child: _buildHeaderLabel(context, _TrackColumn.title)),
            if (!compactLayout && widget.showAlbum) ...[
              const SizedBox(width: _trackCellSpacing),
              Expanded(flex: _TrackColumn.album.flex!, child: _buildHeaderLabel(context, _TrackColumn.album)),
            ],
            if (!compactLayout) ...[
              const SizedBox(width: _trackCellSpacing),
              SizedBox(
                width: _TrackColumn.plays.width!,
                child: _buildHeaderLabel(context, _TrackColumn.plays),
              ),
            ],
            if (widget.showSyncStatus) ...[
              const SizedBox(width: _trackCellSpacing),
              SizedBox(
                width: _TrackColumn.sync.width!,
                child: _buildHeaderLabel(context, _TrackColumn.sync),
              ),
            ],
            const SizedBox(width: _trackCellSpacing),
            SizedBox(
              width: _TrackColumn.duration.width!,
              child: _buildHeaderLabel(context, _TrackColumn.duration),
            ),
            if (!phoneSize) ...[
              const SizedBox(width: _trackCellSpacing),
              SizedBox(width: _TrackColumn.action.width!),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrackListItem extends StatefulWidget {
  final int index;
  final AudioModel track;
  final List<ItemAction> Function() actionsBuilder;
  final TrackTapCallback? onTap;
  final TrackArtistTapCallback? onArtistTap;
  final TrackSecondaryTapCallback? onSecondaryTap;
  final Function(AudioModel track)? onTrackPlayTap;
  final bool showAlbum;
  final bool compactLayout;
  final bool phoneSize;
  final int? showDiscSplit;
  final bool showSyncStatus;
  final bool isSelected;

  const _TrackListItem({
    super.key,
    required this.index,
    required this.track,
    required this.actionsBuilder,
    this.onTrackPlayTap,
    this.onTap,
    this.onArtistTap,
    this.onSecondaryTap,
    this.showAlbum = true,
    required this.compactLayout,
    required this.phoneSize,
    this.showDiscSplit,
    this.showSyncStatus = false,
    this.isSelected = false,
  });

  @override
  State<_TrackListItem> createState() => _TrackListItemState();
}

class _TrackListItemState extends State<_TrackListItem> {
  final ValueNotifier<bool> _hovering = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hovering.dispose();
    super.dispose();
  }

  Future<void> _showContextMenu(Offset globalPosition, [List<ItemAction>? prebuiltActions]) async {
    final actions = prebuiltActions ?? widget.actionsBuilder();
    if (actions.isEmpty) return;
    final position = RelativeRect.fromLTRB(globalPosition.dx, globalPosition.dy, globalPosition.dx, globalPosition.dy);
    await showMenu(
      context: context,
      position: position,
      items: actions.popupMenuItems(useIcons: true),
    );
  }

  void _handleHover(bool hovering) {
    if (_hovering.value != hovering) {
      _hovering.value = hovering;
    }
  }

  @override
  Widget build(BuildContext context) {
    final trackArtists = widget.track.artists.isNotEmpty
        ? widget.track.artists.map((e) => e.name).join(', ')
        : null;
    final durationText = widget.track.overview.runTime?.readAbleDuration;
    final playCountText = widget.track.userData.playCount > 0 ? 'x${widget.track.userData.playCount}' : '-';

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final radius = FladderTheme.smallShape.borderRadius;
    final compactLayout = widget.compactLayout;
    final phoneSize = widget.phoneSize;
    final primaryImage = widget.track.images?.primary;

    final needsHoverArt =
        !widget.showAlbum || widget.onTrackPlayTap != null || widget.track.userData.isFavourite == true;
    final staticAlbumBox = widget.showAlbum
        ? (primaryImage != null
              ? Container(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    color: colorScheme.surfaceContainer,
                    border: Border.all(width: 1, color: Colors.white.withAlpha(45)),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: FladderImage(image: primaryImage, fit: BoxFit.cover),
                )
              : DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    color: colorScheme.surfaceContainer,
                    border: Border.all(width: 1, color: Colors.white.withAlpha(45)),
                  ),
                ))
        : null;

    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12).add(const EdgeInsets.only(left: 4, right: 16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox.square(
            dimension: _TrackColumn.position.width!,
            child: !needsHoverArt && staticAlbumBox != null
                ? staticAlbumBox
                : ValueListenableBuilder<bool>(
                    valueListenable: _hovering,
                    child: staticAlbumBox,
                    builder: (context, hovering, albumArt) => Stack(
                      alignment: Alignment.center,
                      children: [
                        if (albumArt != null)
                          albumArt
                        else if (!hovering)
                          Text('${widget.index}', style: textTheme.bodyLarge),
                        if (widget.track.userData.isFavourite == true)
                          Align(
                            alignment: Alignment.topRight,
                            child: Transform.translate(
                              offset: const Offset(6, -6),
                              child: Icon(IconsaxPlusBold.heart, color: colorScheme.primary),
                            ),
                          ),
                        if (hovering)
                          IconButton(
                            onPressed: widget.onTrackPlayTap != null
                                ? () => widget.onTrackPlayTap?.call(widget.track)
                                : null,
                            icon: const Icon(IconsaxPlusBold.play),
                          ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(width: _trackCellSpacing),
          Expanded(
            flex: _TrackColumn.title.flex!,
            child: trackArtists == null
                ? Text(widget.track.name, style: textTheme.titleMedium)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.track.name, style: textTheme.titleMedium),
                      const SizedBox(height: 4),
                      ClickableText(
                        text: trackArtists,
                        style: textTheme.bodySmall,
                        onTap: widget.onArtistTap != null ? () => widget.onArtistTap?.call(widget.track) : null,
                      ),
                    ],
                  ),
          ),
          if (!compactLayout && widget.showAlbum && _TrackColumn.album.flex != null) ...[
            const SizedBox(width: _trackCellSpacing),
            Expanded(
              flex: _TrackColumn.album.flex!,
              child: ClickableText(
                text: widget.track.album ?? '',
                onTap: widget.track.album != null ? () => widget.track.parentBaseModel.navigateTo(context) : null,
              ),
            ),
          ],
          if (!compactLayout) ...[
            const SizedBox(width: _trackCellSpacing),
            SizedBox(
              width: _TrackColumn.plays.width,
              child: Text(
                playCountText,
                style: textTheme.bodySmall?.copyWith(color: Colors.white54),
                textAlign: TextAlign.end,
              ),
            ),
          ],
          if (widget.showSyncStatus) ...[
            const SizedBox(width: _trackCellSpacing),
            SizedBox(
              width: _TrackColumn.sync.width,
              child: Consumer(
                builder: (context, ref, _) => ref.watch(syncedItemProvider(widget.track)).when(
                      error: (error, stackTrace) => const SizedBox.shrink(),
                      data: (syncedItem) {
                        if (syncedItem == null) {
                          return const SizedBox.shrink();
                        }
                        return Align(
                          alignment: Alignment.centerRight,
                          child: SyncButton(item: widget.track, syncedItem: syncedItem),
                        );
                      },
                      loading: () => const SizedBox.shrink(),
                    ),
              ),
            ),
          ],
          const SizedBox(width: _trackCellSpacing),
          SizedBox(
            width: _TrackColumn.duration.width,
            child: Text(
              durationText ?? '',
              style: textTheme.bodySmall,
              textAlign: TextAlign.end,
            ),
          ),
          if (!phoneSize) ...[
            const SizedBox(width: _trackCellSpacing),
            SizedBox(
              width: _TrackColumn.action.width,
              child: PopupMenuButton(
                itemBuilder: (context) => widget.actionsBuilder().popupMenuItems(useIcons: true),
              ),
            ),
          ],
        ],
      ),
    );

    final onTap = widget.onTap != null ? () => widget.onTap?.call(widget.track) : null;
    final onLongPress = widget.onSecondaryTap != null
        ? () {
            showBottomSheetPill(
              context: context,
              item: widget.track,
              content: (scrollContext, scrollController) => Consumer(
                builder: (context, ref, _) => ListView(
                  shrinkWrap: true,
                  controller: scrollController,
                  children: widget.track.generateActions(context, ref).listTileItems(scrollContext, useIcons: true),
                ),
              ),
            );
          }
        : null;
    Future<void> onSecondaryTapDown(TapDownDetails details) async {
      final actions = widget.actionsBuilder();
      if (actions.isNotEmpty) {
        await _showContextMenu(details.globalPosition, actions);
        return;
      }
      widget.onSecondaryTap?.call(widget.track, details);
    }

    final focusTile = FocusButton(
      onHover: _handleHover,
      onTap: onTap,
      onLongPress: onLongPress,
      onSecondaryTapDown: onSecondaryTapDown,
      borderRadius: BorderRadius.circular(12),
      clip: false,
      onFocusChanged: (focus) {
        if (focus) {
          context.ensureVisible();
        }
      },
      // Above the button's ink, so the row's own buttons (play, artist, album, menu) get their taps; its texts pass
      // theirs on.
      overlays: [
        GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTapDown: onSecondaryTapDown,
          child: rowContent,
        ),
      ],
    );

    final itemTile = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: widget.isSelected ? colorScheme.primaryContainer.withAlpha(80) : Colors.transparent,
      ),
      child: focusTile,
    );

    if (widget.showDiscSplit == null) return itemTile;

    return Column(
      children: [
        if (widget.showDiscSplit != 1) const Divider(),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              context.localized.disc(widget.showDiscSplit ?? 1),
              style: textTheme.titleMedium,
            ),
          ),
        ),
        itemTile,
      ],
    );
  }
}
