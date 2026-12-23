import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/folder_model.dart';

/// Book covers are portrait: the tiles of a book list show them whole, at this width / height.
const bookCoverRatio = 2 / 3;

/// Books and the folders of series, nothing else. Folders alone say nothing of what they hold, unless they come from a
/// books library ([inBooksLibrary]).
bool isBookList(List<ItemBaseModel> items, {bool inBooksLibrary = false}) =>
    items.isNotEmpty &&
    items.every((e) => e is BookModel || e is FolderModel) &&
    (inBooksLibrary || items.any((e) => e is BookModel));

/// What a poster takes under its picture: the title, then smaller lines ([lines] in all).
double posterTextHeight(BuildContext context, int lines) {
  final theme = Theme.of(context).textTheme;
  final scaler = MediaQuery.textScalerOf(context);
  double line(TextStyle? style) => (scaler.scale(style?.fontSize ?? 14) * (style?.height ?? 1.5)).ceilToDouble();
  return line(theme.titleMedium) + line(theme.titleSmall) * (lines - 1);
}

/// A grid whose cells hold a whole cover and the text under it, whatever the width of the columns.
class BookGridDelegate extends SliverGridDelegate {
  final int crossAxisCount;
  final double spacing;
  final double textHeight;
  const BookGridDelegate({required this.crossAxisCount, required this.spacing, required this.textHeight});

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final width = (constraints.crossAxisExtent - spacing * (crossAxisCount - 1)) / crossAxisCount;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: spacing,
      mainAxisSpacing: spacing,
      mainAxisExtent: (width < 0 ? 0 : width) / bookCoverRatio + textHeight,
    ).getLayout(constraints);
  }

  @override
  bool shouldRelayout(BookGridDelegate oldDelegate) =>
      oldDelegate.crossAxisCount != crossAxisCount ||
      oldDelegate.spacing != spacing ||
      oldDelegate.textHeight != textHeight;
}
