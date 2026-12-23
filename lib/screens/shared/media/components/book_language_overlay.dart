import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/folder_model.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/status_card.dart';

/// "EN" on a book or a series in English, to tell it from the French version.
class BookLanguageOverlay extends StatelessWidget {
  final ItemBaseModel poster;

  const BookLanguageOverlay({required this.poster, super.key});

  @override
  Widget build(BuildContext context) {
    final isBook = poster is BookModel || poster is FolderModel;
    if (!isBook || BookLanguage.of(poster.overview.tags, poster.name) != BookLanguage.english) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topLeft,
        child: StatusCard(
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              'EN',
              semanticsLabel: BookLanguage.english.label(context.localized),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}
