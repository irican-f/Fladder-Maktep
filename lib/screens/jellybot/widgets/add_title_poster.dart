import 'package:material_ui/material_ui.dart';

import 'package:cached_network_image/cached_network_image.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';
import 'package:fladder/util/book_texts.dart';
import 'package:fladder/util/localization_helper.dart';

/// A 2:3 poster for a title of the Ajouter flow, or a typographic one (the title on a tinted card) when there is
/// no image or it fails to load.
class AddTitlePoster extends StatelessWidget {
  final String title;
  final String? posterUrl;
  final Widget? badge;

  const AddTitlePoster({required this.title, this.posterUrl, this.badge, super.key});

  @override
  Widget build(BuildContext context) {
    final url = posterUrl ?? '';
    final typographic = _TypographicPoster(title: title);
    return AspectRatio(
      aspectRatio: 2 / 3,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url.isEmpty)
              typographic
            else
              CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, _) => typographic,
                errorWidget: (_, _, _) => typographic,
              ),
            if (badge != null)
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: Align(alignment: Alignment.topLeft, child: badge!),
              ),
          ],
        ),
      ),
    );
  }
}

/// First letter or digit of up to two words of [title], upper-cased: "I Want To Eat Your Pancreas" → "IW".
String posterInitials(String title) {
  final firstChar = RegExp(r'[\p{L}\p{N}]', unicode: true);
  return title
      .split(RegExp(r'\s+'))
      .map((word) => firstChar.firstMatch(word)?.group(0))
      .whereType<String>()
      .take(2)
      .join()
      .toUpperCase();
}

class _TypographicPoster extends StatelessWidget {
  final String title;
  const _TypographicPoster({required this.title});

  /// Under this width (list rows) the poster shows the title's initials, not the title.
  static const _initialsBelow = 100.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final baseStyle = Theme.of(
      context,
    ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, height: 1.1, color: scheme.onSecondaryContainer);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.secondaryContainer, scheme.surfaceContainerLowest],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < _initialsBelow) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(posterInitials(title), maxLines: 1, style: baseStyle),
                ),
              ),
            );
          }
          const padding = 14.0;
          final width = constraints.maxWidth - 2 * padding;
          final style = baseStyle?.copyWith(fontSize: _fontSizeFitting(context, baseStyle, width));
          return Padding(
            padding: const EdgeInsets.all(padding),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Text(title, maxLines: 4, overflow: TextOverflow.ellipsis, style: style),
            ),
          );
        },
      ),
    );
  }

  /// The base font size, shrunk so the longest word fits on one line: words never break in the middle.
  double? _fontSizeFitting(BuildContext context, TextStyle? style, double width) {
    final size = style?.fontSize;
    if (size == null || width <= 0) {
      return size;
    }
    var widest = 0.0;
    for (final word in title.split(RegExp(r'\s+'))) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      if (painter.width > widest) {
        widest = painter.width;
      }
      painter.dispose();
    }
    return widest > width ? size * width / widest * 0.98 : size;
  }
}

/// "Film", "Série", "Anime" or "Livre".
String addTitleTypeLabel(BuildContext context, AddTitleType? type) => switch (type) {
  AddTitleType.series => context.localized.jellybotShow,
  AddTitleType.anime => context.localized.jellybotAnime,
  AddTitleType.book => context.localized.bookType,
  _ => context.localized.jellybotMovie,
};

/// The type of a found title. "Roman" tells a novel from the manga of the same title.
String addTitleLabel(BuildContext context, AddTitleDto title) =>
    bookOf(title)?.novel == true ? context.localized.bookTypeNovel : addTitleTypeLabel(context, title.type);

/// "Film · 2024 · 2 h 46", "Série · 2024 · 1 saison", "Livre · 1997 · 12 tomes et 3 chapitres".
String addTitleMeta(BuildContext context, AddTitleDto title) {
  final l10n = context.localized;
  final runtime = title.runtimeMinutes ?? 0;
  final seasons = addSeasonsOf(title).length;
  return [
    addTitleLabel(context, title),
    if (bookOf(title) case final book?) ?shownLanguageOf(book)?.label(l10n),
    if (title.year != null) '${title.year}',
    if (!isSeriesLike(title) && runtime > 0)
      runtime >= 60
          ? l10n.jellybotRuntimeHours(runtime ~/ 60, (runtime % 60).toString().padLeft(2, '0'))
          : l10n.jellybotRuntimeMinutes(runtime),
    if (isSeriesLike(title) && seasons > 0) l10n.jellybotAddSeasonCount(seasons),
    if (bookOf(title) case final book?) ?bookListedText(l10n, book),
  ].join(' · ');
}
