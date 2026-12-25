import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/jellybot/live_tv_channels.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/providers/live_tv_opening_provider.dart';
import 'package:fladder/theme.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/fladder_image.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/ensure_visible.dart';
import 'package:fladder/widgets/shared/item_actions.dart';
import 'package:fladder/widgets/shared/modal_bottom_sheet.dart';

/// Logos are drawn for white pages as for black ones: both are readable on this grey.
const liveTvLogoPlate = Color(0xFF74767E);

const _nameSize = 16.0;
const _nameLineHeight = 1.25;
const _namePadding = 8.0;

/// Tiles of one size, on the page and in the player.
class LiveTvGridLayout {
  static const gap = 12.0;

  final int columns;
  final double tileHeight;
  final double logoHeight;
  const LiveTvGridLayout._({required this.columns, required this.tileHeight, required this.logoHeight});

  factory LiveTvGridLayout.of(BuildContext context, double width) {
    // On TV always five: opening the menu narrows the page, and must not move every channel.
    final isTv = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad && width >= 600;
    final target = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone ? 150 : 180;
    final columns = isTv ? 5 : ((width + gap) / (target + gap)).floor().clamp(2, 9);
    final logoHeight = (width - gap * (columns - 1)) / columns * 0.54;
    final name = MediaQuery.textScalerOf(context).scale(_nameSize) * _nameLineHeight * 2 + _namePadding * 2;
    return LiveTvGridLayout._(columns: columns, tileHeight: logoHeight + name, logoHeight: logoHeight);
  }

  double get rowExtent => tileHeight + gap;

  SliverGridDelegate get delegate => SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    mainAxisSpacing: gap,
    crossAxisSpacing: gap,
    mainAxisExtent: tileHeight,
  );
}

/// One channel: its logo above its name, or its name alone, large. Two thirds of the channels have no logo.
class LiveTvTile extends ConsumerStatefulWidget {
  final LiveTvEntry entry;
  final LiveTvGridLayout layout;
  final VoidCallback onOpen;
  final bool autofocus;

  /// The channel playing now.
  final bool isCurrent;

  const LiveTvTile({
    required this.entry,
    required this.layout,
    required this.onOpen,
    this.autofocus = false,
    this.isCurrent = false,
    super.key,
  });

  @override
  ConsumerState<LiveTvTile> createState() => _LiveTvTileState();
}

class _LiveTvTileState extends ConsumerState<LiveTvTile> {
  bool _logoFailed = false;

  @override
  void didUpdateWidget(covariant LiveTvTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.logoUrl != widget.entry.logoUrl) {
      _logoFailed = false;
    }
  }

  List<ItemAction> _actions() {
    final l10n = context.localized;
    final isFavourite = ref.read(liveTvMemoriesProvider).favourites.contains(widget.entry.id);
    return [
      ItemActionButton(icon: const Icon(IconsaxPlusLinear.play), label: Text(l10n.watch), action: widget.onOpen),
      ItemActionButton(
        icon: Icon(isFavourite ? IconsaxPlusLinear.heart_slash : IconsaxPlusLinear.heart),
        label: Text(isFavourite ? l10n.removeAsFavorite : l10n.addAsFavorite),
        action: () => ref.read(liveTvMemoriesProvider.notifier).toggleFavourite(widget.entry.id),
      ),
    ];
  }

  void _showMenu() {
    final actions = _actions();
    var hasFocus = AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad;
    showBottomSheetPill(
      context: context,
      content: (sheetContext, scrollController) {
        if (!hasFocus) {
          hasFocus = true;
          // The first action, or the remote would have nothing under it.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (sheetContext.mounted) {
              FocusScope.of(sheetContext).nextFocus();
            }
          });
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(widget.entry.name, style: Theme.of(sheetContext).textTheme.titleLarge),
            ),
            ...actions.listTileItems(sheetContext, useIcons: true),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entry = widget.entry;
    final isOpening = ref.watch(liveTvOpeningProvider.select((id) => id == entry.id));
    final isFavourite = ref.watch(liveTvMemoriesProvider.select((memory) => memory.favourites.contains(entry.id)));
    final foreground = widget.isCurrent ? scheme.onPrimaryContainer : scheme.onSurface;
    final logoUrl = _logoFailed ? null : entry.logoUrl;
    final radius = FladderTheme.smallShape.borderRadius;

    return Semantics(
      label: isFavourite ? '${entry.name}, ${context.localized.favorites}' : entry.name,
      button: true,
      selected: widget.isCurrent,
      excludeSemantics: true,
      onTap: widget.onOpen,
      child: FocusButton(
        autoFocus: widget.autofocus,
        onTap: widget.onOpen,
        onLongPress: _showMenu,
        onSecondaryTapDown: (details) => showItemContextMenu(context, ref, details.globalPosition, _actions()),
        onFocusChanged: (focused) {
          if (focused && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad) {
            unawaited(context.ensureVisible());
          }
        },
        child: ClipRRect(
          borderRadius: radius,
          child: ColoredBox(
            color: widget.isCurrent ? scheme.primaryContainer : scheme.surfaceContainerHigh,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (logoUrl == null)
                  _NameAlone(name: entry.name, color: foreground)
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: widget.layout.logoHeight,
                        child: _Logo(
                          url: logoUrl,
                          height: widget.layout.logoHeight,
                          onFailed: () => setState(() => _logoFailed = true),
                        ),
                      ),
                      Expanded(
                        child: _NameBelow(name: entry.name, color: foreground),
                      ),
                    ],
                  ),
                if (isFavourite)
                  PositionedDirectional(
                    top: 8,
                    end: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: scheme.surface.withValues(alpha: 0.8), shape: BoxShape.circle),
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: Icon(IconsaxPlusBold.heart, size: 14, color: scheme.primary),
                      ),
                    ),
                  ),
                if (isOpening)
                  ColoredBox(
                    color: scheme.surface.withValues(alpha: 0.7),
                    child: const Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NameBelow extends StatelessWidget {
  final String name;
  final Color color;
  const _NameBelow({required this.name, required this.color});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Text(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(color: color, fontSize: _nameSize, height: _nameLineHeight),
      ),
    ),
  );
}

class _NameAlone extends StatelessWidget {
  final String name;
  final Color color;
  const _NameAlone({required this.name, required this.color});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Text(
        name,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(color: color, fontSize: 20, height: 1.2, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

class _Logo extends StatelessWidget {
  final String url;
  final double height;
  final VoidCallback onFailed;
  const _Logo({required this.url, required this.height, required this.onFailed});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: liveTvLogoPlate,
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: FladderImage(
        image: ImageData(path: url, key: url),
        fit: BoxFit.contain,
        decodeHeight: (height * MediaQuery.devicePixelRatioOf(context)).round(),
        imageErrorBuilder: (_, _, _) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              onFailed();
            }
          });
          return const SizedBox.shrink();
        },
      ),
    ),
  );
}
