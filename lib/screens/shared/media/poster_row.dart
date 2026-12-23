import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart' as jelly;
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/screens/shared/media/poster_widget.dart';
import 'package:fladder/screens/shared/media/tv_poster_row.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/books/book_tiles.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/item_base_model/item_base_model_extensions.dart';
import 'package:fladder/widgets/shared/horizontal_list.dart';

class PosterRow extends ConsumerWidget {
  final List<ItemBaseModel> posters;
  final String label;
  final double? collectionAspectRatio;
  final Function()? onLabelClick;
  final EdgeInsets contentPadding;
  final Function(ItemBaseModel focused)? onFocused;
  final List<jelly.ImageType>? imagePriority;
  final bool tvMode;
  final bool showSyncStatus;
  final double revealAlignment;

  /// The row comes from a books library: its folders are series, with a cover.
  final bool inBooksLibrary;

  /// Hint shown next to the row title.
  final String? subtext;

  /// Line under a poster's title, by index (not shown in [tvMode]).
  final String? Function(int index)? posterSubtitle;

  /// Lines under a poster.
  static const _posterLines = 3;

  const PosterRow({
    required this.posters,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 16),
    required this.label,
    this.collectionAspectRatio,
    this.onLabelClick,
    this.onFocused,
    this.imagePriority,
    this.tvMode = false,
    this.showSyncStatus = false,
    this.revealAlignment = 0.5,
    this.inBooksLibrary = false,
    this.subtext,
    this.posterSubtitle,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = isBookList(posters, inBooksLibrary: inBooksLibrary);
    var dominantRatio = collectionAspectRatio ?? posters.getMostCommonType.aspectRatio;
    if (tvMode) {
      return TVPosterRow(
        posters: posters,
        label: label,
        primaryRatio: dominantRatio,
        contentPadding: contentPadding,
        onLabelClick: onLabelClick,
        onFocused: onFocused,
        autoFocus: ref.read(argumentsStateProvider).htpcMode ? FocusProvider.autoFocusOf(context) : false,
      );
    }
    double? height;
    if (books) {
      // As tall as a row of films, and as wide as a whole cover needs.
      final ratio = FladderItemType.book.aspectRatio;
      final size = AdaptiveLayout.poster(context).size;
      final scale = ref.watch(clientSettingsProvider.select((value) => value.posterSize));
      height = size * scale / math.pow(ratio, 0.55) * 0.72;
      final cover = math.max(height - posterTextHeight(context, _posterLines), height / 3);
      dominantRatio = cover * bookCoverRatio / height;
    }
    return HorizontalList(
      height: height,
      contentPadding: contentPadding,
      label: label,
      subtext: subtext,
      autoFocus: ref.read(argumentsStateProvider).htpcMode ? FocusProvider.autoFocusOf(context) : false,
      onLabelClick: onLabelClick,
      dominantRatio: dominantRatio,
      items: posters,
      revealAlignment: revealAlignment,
      onFocused: (index) => onFocused?.call(posters[index]),
      itemBuilder: (context, index) {
        final poster = posters[index];
        final subtitle = posterSubtitle?.call(index);
        return PosterWidget(
          key: Key(poster.id),
          poster: poster,
          subTitle: subtitle == null
              ? null
              : Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
          aspectRatio: dominantRatio,
          showSyncStatus: showSyncStatus,
          imagePriority: books ? null : imagePriority,
        );
      },
    );
  }
}
