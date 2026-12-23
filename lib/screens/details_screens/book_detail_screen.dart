import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/details_screens/components/book_series_list.dart';
import 'package:fladder/screens/details_screens/components/overview_header.dart';
import 'package:fladder/screens/shared/detail_scaffold.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/media/components/media_play_button.dart';
import 'package:fladder/screens/shared/media/expanding_text.dart';
import 'package:fladder/screens/shared/media/external_urls.dart';
import 'package:fladder/theme.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/books/book_labels.dart';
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

  final chaptersKey = GlobalKey();
  final chapterFocusNode = FocusNode();

  @override
  void dispose() {
    chapterFocusNode.dispose();
    super.dispose();
  }

  Future<void> openBook(BuildContext context, BookModel book, {bool restart = false}) async {
    final unsupported = book.unsupportedLabel(context.localized);
    if (unsupported != null) {
      FladderSnack.show(unsupported, context: context);
      return;
    }
    await book.play(context, ref, provider: provider, currentPage: restart ? 0 : null);
  }

  void goToChapters() {
    if (AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad) {
      // The focused row scrolls into view.
      chapterFocusNode.requestFocus();
      return;
    }
    final target = chaptersKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, alignment: 0.15, duration: const Duration(milliseconds: 300));
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = ref.watch(provider);
    final progress = details.progress;
    // One-shots and single novels keep the plain book page.
    final isSeries = details.chapters.length > 1;
    final resume = progress.resume;
    final shown = details.nextUp;
    final opened = details.chapters.firstWhereOrNull((e) => e.id == widget.item.id) ?? details.book;
    final title = isSeries
        ? details.parentModel?.name ?? widget.item.name
        : (details.book ?? widget.item).displayTitle(context.localized);
    final hasMainButton = !isSeries || resume.kind != ResumeKind.upToDate;
    return DetailScaffold(
      label: title,
      windowTitle: title,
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
      backDrops: details.cover,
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
                            logoAlignment: AdaptiveLayout.viewSizeOf(context) == ViewSize.phone
                                ? Alignment.bottomCenter
                                : Alignment.bottomLeft,
                            summary: isSeries ? _ReadingHeadline(progress: progress) : null,
                            mainButton: hasMainButton
                                ? Builder(
                                    builder: (context) {
                                      //Wrapped so the correct context is used for refreshing the pages
                                      return MediaPlayButton(
                                        item: shown,
                                        label: _mainLabel(context, progress, shown, isSeries),
                                        showRestartOption: resume.kind == ResumeKind.unfinished,
                                        onPressed: (restart) => resume.kind == ResumeKind.chooseChapter
                                            ? goToChapters()
                                            : openBook(context, shown, restart: restart),
                                      );
                                    },
                                  )
                                : null,
                            // Beside the title, not as a logo: a logo replaces the name.
                            poster: _Cover(image: details.book?.getPosters?.primary),
                            productionYear: shown.overview.productionYear?.toString(),
                            runTime: shown.overview.runTime,
                            genres: shown.overview.genreItems,
                            studios: shown.overview.studios,
                            officialRating: shown.overview.parentalRating,
                            communityRating: shown.overview.communityRating,
                          ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (details.parentModel != null)
                              SelectableIconButton(
                                autofocus: !hasMainButton && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad,
                                onPressed: () async => await ref
                                    .read(userProvider.notifier)
                                    .setAsFavorite(!details.parentModel!.userData.isFavourite, details.parentModel!.id),
                                selected: details.parentModel!.userData.isFavourite,
                                selectedIcon: IconsaxPlusBold.heart,
                                icon: IconsaxPlusLinear.heart,
                              )
                            else
                              SelectableIconButton(
                                autofocus: !hasMainButton && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad,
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
                                      (element) async => await ref
                                          .read(userProvider.notifier)
                                          .markAsPlayed(!details.collectionPlayed, element.id),
                                    ),
                                    selected: details.collectionPlayed,
                                    selectedIcon: Icons.check_circle_rounded,
                                    icon: Icons.check_circle_outline_rounded,
                                  ),
                                );
                              },
                            ),
                          ],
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
                  progress: progress,
                  onOpen: openBook,
                  chaptersKey: chaptersKey,
                  chapterFocusNode: chapterFocusNode,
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

String? _mainLabel(BuildContext context, ReadingProgress progress, BookModel book, bool isSeries) {
  final l10n = context.localized;
  if (!isSeries) {
    return book.userData.played ? l10n.bookReadAgain : null;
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
  const _Cover({required this.image});

  @override
  Widget build(BuildContext context) {
    if (image == null) {
      return const SizedBox.shrink();
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 240, maxWidth: 180),
      child: ClipRRect(
        borderRadius: FladderTheme.smallShape.borderRadius,
        child: FladderImage(image: image, fit: BoxFit.contain, disableBlur: true),
      ),
    );
  }
}

/// Where the user stopped, above the button.
class _ReadingHeadline extends StatelessWidget {
  final ReadingProgress progress;
  const _ReadingHeadline({required this.progress});

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final style = Theme.of(context).textTheme.titleMedium;
    final centered = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone;
    final resume = progress.resume;
    final lines = [
      if (progress.lastTomeRead case final tome?) l10n.bookLastTomeRead(tome),
      if (progress.lastChapterRead case final chapter?) l10n.bookLastChapterRead(chapter.numberLabel),
      if (resume.fromChapter case final chapter?) l10n.bookResumeFromChapter(resume.book!.unitTitle(l10n), chapter),
    ];
    final upToDate = resume.kind == ResumeKind.upToDate;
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
