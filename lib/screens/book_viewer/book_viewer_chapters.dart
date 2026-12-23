import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/fladder_image.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/modal_side_sheet.dart';
import 'package:fladder/util/books/book_labels.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

Future<void> showBookViewerChapters(
  BuildContext context,
  StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider, {
  Function(BookModel book)? onPressed,
  bool chaptersOnly = false,
}) async {
  if (AdaptiveLayout.of(context).isDesktop) {
    return showModalSideSheet(
      context,
      content: BookViewerChapters(provider: provider, onPressed: onPressed, chaptersOnly: chaptersOnly),
    );
  } else {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => BookViewerChapters(provider: provider, onPressed: onPressed, chaptersOnly: chaptersOnly),
    );
  }
}

class BookViewerChapters extends ConsumerWidget {
  final StateNotifierProvider<BookDetailsProviderNotifier, BookProviderModel> provider;
  final Function(BookModel book)? onPressed;
  final bool chaptersOnly;
  const BookViewerChapters({required this.provider, this.onPressed, this.chaptersOnly = false, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentBook = ref.watch(bookViewerProvider.select((value) => value.book));
    final books = ref.watch(provider.select((value) => value.chapters));
    final chapters = chaptersOnly ? books.where((e) => e.unit.kind == BookUnitKind.chapter) : books;

    return Column(
      mainAxisSize: MainAxisSize.max,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(context.localized.bookReaderBooks, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        const Divider(),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              ...chapters.map((book) {
                final bool current = currentBook == book;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Card(
                      elevation: current ? 10 : 3,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 80),
                        alignment: Alignment.center,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          leading: AspectRatio(
                            aspectRatio: 1,
                            child: Card(child: FladderImage(image: book.getPosters?.primary)),
                          ),
                          title: Text(book.unitTitle(context.localized)),
                          trailing: current
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                                  child: Icon(Icons.visibility_rounded, color: Theme.of(context).colorScheme.primary),
                                )
                              : FilledButton(
                                  onPressed: () => onPressed?.call(book),
                                  style: ElevatedButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  ),
                                  child: const Icon(Icons.read_more_rounded),
                                ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
              SizedBox(height: MediaQuery.of(context).padding.bottom),
            ],
          ),
        ),
      ],
    );
  }
}
