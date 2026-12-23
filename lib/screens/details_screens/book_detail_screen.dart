import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/details_screens/components/book_cover_placeholder.dart';
import 'package:fladder/screens/details_screens/components/book_series_list.dart';
import 'package:fladder/screens/details_screens/components/overview_header.dart';
import 'package:fladder/screens/shared/detail_scaffold.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/media/components/chip_button.dart';
import 'package:fladder/screens/shared/media/components/media_play_button.dart';
import 'package:fladder/screens/shared/media/expanding_text.dart';
import 'package:fladder/screens/shared/media/external_urls.dart';
import 'package:fladder/screens/syncing/book_downloads.dart';
import 'package:fladder/theme.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/books/book_labels.dart';
import 'package:fladder/util/books/book_tiles.dart';
import 'package:fladder/util/books/reading_progress.dart';
import 'package:fladder/util/fladder_image.dart';
import 'package:fladder/util/item_base_model/item_base_model_extensions.dart';
import 'package:fladder/util/item_base_model/play_item_helpers.dart';
import 'package:fladder/util/list_padding.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/router_extension.dart';
import 'package:fladder/util/widget_extensions.dart';
import 'package:fladder/widgets/shared/selectable_icon_button.dart';

class BookDetailScreen extends ConsumerStatefulWidget {
  final BookModel item;
  const BookDetailScreen({required this.item, super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends ConsumerState<BookDetailScreen> {
  StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> get provider =>
      bookDetailsProvider(widget.item.id);

  final listKey = GlobalKey<BookSeriesListState>();

  /// The library filtered on a type or a genre. [name] makes it a page of its own: the same library may be open
  /// underneath, with other filters. Not recursive, or every tome would show beside its series.
  void openLibrary(String libraryId, String name, {Map<String, bool>? tags, Map<String, bool>? genres}) =>
      LibrarySearchRoute(parentId: [libraryId, name], tags: tags, genres: genres, recursive: false).push(context);

  Future<void> openBook(BuildContext context, BookModel book, {bool restart = false}) async {
    if (!ref.read(provider).canOpen(book)) {
      FladderSnack.show(context.localized.bookNotOnDevice(book.unitTitle(context.localized)), context: context);
      return;
    }
    if (!book.playAble) {
      FladderSnack.show(context.localized.bookNoDownloadRight, context: context);
      return;
    }
    await book.play(context, ref, provider: provider, currentPage: restart ? 0 : null);
  }

  Timer? _offlineCheck;

  /// Nothing else asks whether the server is back while the user stays on this page.
  void askWhileOffline(bool offline) {
    _offlineCheck?.cancel();
    _offlineCheck = !offline
        ? null
        : Timer.periodic(const Duration(seconds: 15), (_) {
            if (mounted && TickerMode.valuesOf(context).enabled) {
              ref.read(connectivityStatusProvider.notifier).checkConnectivity(immediate: true);
            }
          });
  }

  @override
  void initState() {
    super.initState();
    askWhileOffline(ref.read(offlineStateProvider));
  }

  @override
  void dispose() {
    _offlineCheck?.cancel();
    super.dispose();
  }

  /// After a cut: the pages read meanwhile are sent first, then the page is loaded again.
  Future<void> refreshOnline() async {
    try {
      await ref.read(bookPositionsProvider).flush().timeout(const Duration(seconds: 10));
    } catch (e) {
      log('Reading positions not sent yet', error: e);
    }
    if (mounted) {
      await ref.read(provider.notifier).fetchDetails(widget.item).catchError((Object e) {
        log('Series not refreshed', error: e);
        return null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(offlineStateProvider, (wasOffline, isOffline) {
      askWhileOffline(isOffline);
      if (wasOffline == true && !isOffline) {
        refreshOnline();
      } else if (isOffline) {
        // What is on this device takes over.
        ref.read(provider.notifier).fetchDetails(widget.item).ignore();
      }
    });
    final details = ref.watch(provider);
    final progress = details.progress;
    // One-shots and single novels keep the plain book page.
    final isSeries = details.chapters.length > 1;
    final resume = progress.resume;
    final nextUp = details.nextUp;
    final shown = details.openable ?? nextUp;
    final missing = nextUp != null && !details.canOpen(nextUp) ? nextUp : null;
    final downloads = ref.watch(details.downloadsProvider).value ?? const <String, SyncedItem>{};
    final opened = details.chapters.firstWhereOrNull((e) => e.id == widget.item.id) ?? details.book;
    // The language is shown beside the type.
    final title = BookLanguage.withoutMark(
      isSeries
          ? details.parentModel?.name ?? opened?.seriesName ?? widget.item.name
          : (details.book ?? widget.item).displayTitle(context.localized),
    );
    final isPhone = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone;
    final cover = details.cover?.primary ?? details.book?.getPosters?.primary;
    final libraryId = details.libraryId;
    final bookTags = <BookTag>[?details.type, ?details.language];
    final otherVersion = details.otherVersion;
    // The readers download the files, which this account may not do.
    final canRead = shown?.canDownload != false;
    final hasMainButton =
        canRead && (!isSeries || resume.kind != ResumeKind.upToDate) && (missing == null || details.openable != null);
    // Without a backdrop there is nothing to leave the screen's top half to: the first tomes show at once.
    final compact = (isSeries || isPhone) && !(details.cover?.backDrop?.isNotEmpty ?? false);
    final topSpace =
        MediaQuery.paddingOf(context).top +
        AdaptiveLayout.of(context).topBarHeight +
        // Under the page's own buttons, which a TV doesn't have.
        (AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad ? 24 : 64);
    return DetailScaffold(
      label: title,
      windowTitle: title,
      downloadButton: kIsWeb ? const SizedBox.shrink() : BookDownloadButton(details: details),
      item: opened,
      actions: (context) => opened?.generateActions(
        context,
        ref,
        exclude: {ItemActions.play, ItemActions.playFromStart, ItemActions.details, ItemActions.openParent},
        onDeleteSuccesFully: (item) {
          if (context.mounted) {
            context.router.popBack();
          }
        },
      ),
      backgroundColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
      onRefresh: () async => await ref.read(provider.notifier).fetchDetails(widget.item),
      backDrops: details.backdrop,
      content: (context, padding) => details.book != null
          ? [
              Row(
                children: [
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (shown != null)
                          OverviewHeader(
                            subTitle: isSeries
                                ? null
                                : shown.rangeLabel(context.localized) ?? shown.unsupportedLabel(context.localized),
                            name: title,
                            logoAlignment: Alignment.bottomLeft,
                            summary: isSeries || !canRead || missing != null
                                ? _ReadingHeadline(
                                    progress: isSeries ? progress : null,
                                    canRead: canRead,
                                    missing: missing,
                                  )
                                : null,
                            mainButton: hasMainButton
                                ? Builder(
                                    builder: (context) {
                                      //Wrapped so the correct context is used for refreshing the pages
                                      return MediaPlayButton(
                                        item: shown,
                                        label: _mainLabel(context, progress, shown, isSeries, instead: missing != null),
                                        showRestartOption: resume.kind == ResumeKind.unfinished,
                                        onPressed: (restart) => resume.kind == ResumeKind.chooseChapter
                                            ? listKey.currentState?.showChapters()
                                            : openBook(context, shown, restart: restart),
                                      );
                                    },
                                  )
                                : null,
                            centerButtons: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (details.parentModel != null)
                                  SelectableIconButton(
                                    autofocus:
                                        !hasMainButton && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad,
                                    onPressed: () async => await ref
                                        .read(userProvider.notifier)
                                        .setAsFavorite(
                                          !details.parentModel!.userData.isFavourite,
                                          details.parentModel!.id,
                                        ),
                                    selected: details.parentModel!.userData.isFavourite,
                                    selectedIcon: IconsaxPlusBold.heart,
                                    icon: IconsaxPlusLinear.heart,
                                  )
                                else
                                  SelectableIconButton(
                                    autofocus:
                                        !hasMainButton && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad,
                                    onPressed: () async => await ref
                                        .read(userProvider.notifier)
                                        .setAsFavorite(!details.book!.userData.isFavourite, details.book!.id),
                                    selected: details.book!.userData.isFavourite,
                                    selectedIcon: IconsaxPlusBold.heart,
                                    icon: IconsaxPlusLinear.heart,
                                  ),

                                //This one toggles all books in a collection
                                Builder(
                                  builder: (context) {
                                    return Tooltip(
                                      message: details.collectionPlayed
                                          ? context.localized.bookMarkAllUnread
                                          : context.localized.bookMarkAllRead,
                                      child: SelectableIconButton(
                                        onPressed: () async => await Future.forEach(
                                          details.allBooks,
                                          // Offline the mark is kept on the device, and the request fails.
                                          (element) => ref
                                              .read(userProvider.notifier)
                                              .markAsPlayed(!details.collectionPlayed, element.id)
                                              .then((_) {}, onError: (Object e) => log('Mark not sent yet: $e')),
                                        ),
                                        selected: details.collectionPlayed,
                                        selectedIcon: Icons.check_circle_rounded,
                                        icon: Icons.check_circle_outline_rounded,
                                      ),
                                    );
                                  },
                                ),
                                if (otherVersion != null)
                                  SelectableIconButton(
                                    refreshOnEnd: false,
                                    onPressed: () => otherVersion.item.navigateTo(context, ref: ref),
                                    label: otherVersion.language.readIn(context.localized),
                                    icon: Icons.translate_rounded,
                                  ),
                              ],
                            ),
                            minHeight: compact ? 0 : null,
                            padding: compact ? EdgeInsets.only(top: topSpace) : null,
                            // Beside the title, not as a logo: a logo replaces the name.
                            poster: isPhone
                                ? _PhoneTitle(image: cover, title: title)
                                : _Cover(image: cover, title: title, maxHeight: 240),
                            disableheader: isPhone,
                            productionYear: shown.overview.productionYear?.toString(),
                            runTime: shown.overview.runTime,
                            genres: details.genres,
                            onGenreClicked: libraryId == null
                                ? null
                                : (genre) => openLibrary(libraryId, 'genre ${genre.name}', genres: {genre.name: true}),
                            genreLeading: bookTags.isEmpty
                                ? null
                                : Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final tag in bookTags)
                                        ChipButton(
                                          label: tag.label(context.localized),
                                          onPressed: libraryId == null
                                              ? null
                                              : () => openLibrary(libraryId, 'type ${tag.tag}', tags: {tag.tag: true}),
                                        ),
                                    ],
                                  ),
                            studios: shown.overview.studios,
                            officialRating: shown.overview.parentalRating,
                            communityRating: shown.overview.communityRating,
                          ),
                      ],
                    ),
                  ),
                ],
              ).padding(padding),
              if (shown?.overview.summary.isNotEmpty == true)
                ExpandingText(text: shown!.overview.summary).padding(padding),
              if (isSeries)
                BookSeriesList(
                  key: listKey,
                  progress: progress,
                  onOpen: openBook,
                  downloads: downloads,
                  canOpen: details.canOpen,
                ).padding(padding),
              if (shown?.overview.externalUrls?.isNotEmpty == true)
                Padding(
                  padding: padding,
                  child: ExternalUrlsRow(urls: shown?.overview.externalUrls),
                ),
            ].addPadding(const EdgeInsets.symmetric(vertical: 16))
          : [],
    );
  }
}

/// [instead]: another book than the one to resume at, which is not on this device.
String? _mainLabel(
  BuildContext context,
  ReadingProgress progress,
  BookModel book,
  bool isSeries, {
  required bool instead,
}) {
  final l10n = context.localized;
  if (instead) {
    return l10n.read(book.unitTitle(l10n));
  }
  if (!isSeries) {
    // The title is right above.
    return book.userData.played
        ? l10n.bookReadAgain
        : ReadingProgress.isUnfinished(book)
        ? null
        : l10n.bookRead;
  }
  final started = progress.books.any((e) => e.userData.played || ReadingProgress.isUnfinished(e));
  return switch (progress.resume.kind) {
    ResumeKind.chooseChapter => l10n.bookChooseChapter,
    ResumeKind.unfinished => l10n.bookResume('${book.unitTitle(l10n)} · ${book.positionLabel(l10n)}'),
    _ when started => l10n.bookResume(book.unitTitle(l10n)),
    _ => l10n.read(book.unitTitle(l10n)),
  };
}

class _Cover extends StatelessWidget {
  final ImageData? image;
  final String title;
  final double maxHeight;
  const _Cover({required this.image, required this.title, required this.maxHeight});

  @override
  Widget build(BuildContext context) {
    final placeholder = SizedBox(
      width: maxHeight * bookCoverRatio,
      height: maxHeight,
      child: BookCoverPlaceholder(text: title),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: maxHeight * 0.75),
      child: ClipRRect(
        borderRadius: FladderTheme.smallShape.borderRadius,
        child: image == null
            ? placeholder
            : FladderImage(
                image: image,
                fit: BoxFit.contain,
                disableBlur: true,
                imageErrorBuilder: (_, _, _) => Center(child: placeholder),
              ),
      ),
    );
  }
}

/// The title right under the cover: the header's own title box is 200 px tall, which would push the tomes off a phone.
class _PhoneTitle extends StatelessWidget {
  final ImageData? image;
  final String title;
  const _PhoneTitle({required this.image, required this.title});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 12,
    children: [
      _Cover(image: image, title: title, maxHeight: 180),
      Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
    ],
  );
}

/// Where the user stopped, above the button.
class _ReadingHeadline extends StatelessWidget {
  /// Null for a lone book: its button says it all.
  final ReadingProgress? progress;
  final bool canRead;
  final BookModel? missing;
  const _ReadingHeadline({required this.progress, required this.canRead, required this.missing});

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final style = Theme.of(context).textTheme.titleMedium;
    final centered = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone;
    final resume = progress?.resume;
    final lines = [
      if (progress?.lastTomeRead case final tome?) l10n.bookLastTomeRead(tome),
      if (progress?.lastChapterRead case final chapter?) l10n.bookLastChapterRead(chapter.numberText(l10n)),
      if (resume?.fromChapter case final chapter?) l10n.bookResumeFromChapter(resume!.book!.unitTitle(l10n), chapter),
      if (missing case final missing?) l10n.bookNotOnDevice(missing.unitTitle(l10n)),
      if (!canRead) l10n.bookNoDownloadRight,
    ];
    final upToDate = resume?.kind == ResumeKind.upToDate;
    if (lines.isEmpty && !upToDate) {
      return const SizedBox.shrink();
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      spacing: 6,
      children: [
        for (final line in lines) Text(line, style: style, textAlign: centered ? TextAlign.center : TextAlign.start),
        if (upToDate) SimpleLabel(icon: Icons.check_rounded, label: Text(l10n.bookUpToDate)),
      ],
    );
  }
}
