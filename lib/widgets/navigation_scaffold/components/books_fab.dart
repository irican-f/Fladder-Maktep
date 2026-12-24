import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/widgets/navigation_scaffold/components/adaptive_fab.dart';

/// The search, as on the Accueil; on a phone, whose search is at the top of the page, [add] when JellyBot knows books.
/// It is asked when the button is shown, not while another page is.
class BooksFab extends AdaptiveFab {
  final AdaptiveFab add;
  BooksFab({
    required super.context,
    required super.title,
    required super.key,
    required super.onPressed,
    required super.child,
    required this.add,
  });

  @override
  Widget get normal => Consumer(
    builder: (context, ref, _) =>
        AdaptiveLayout.viewSizeOf(context) == ViewSize.phone && (ref.watch(jellybotKnowsBooksProvider).value ?? false)
        ? add.normal
        : super.normal,
  );
}
