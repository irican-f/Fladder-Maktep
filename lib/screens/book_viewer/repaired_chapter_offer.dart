import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/screens/book_viewer/book_viewer_edge_page.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';

/// On the first page of a chapter that a tome holds damaged and that exists on its own.
class RepairedChapterOffer extends StatefulWidget {
  const RepairedChapterOffer({
    required this.chapter,
    required this.onRead,
    required this.onStay,
    required this.focusNode,
    super.key,
  });

  final BookModel chapter;
  final VoidCallback onRead;
  final VoidCallback onStay;

  /// Around both buttons.
  final FocusNode focusNode;

  @override
  State<RepairedChapterOffer> createState() => _RepairedChapterOfferState();
}

class _RepairedChapterOfferState extends State<RepairedChapterOffer> {
  final _readFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Asked for: the reader already holds the focus, for its keys.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad) {
        _readFocus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _readFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final number = '${widget.chapter.unit.number}';
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Focus(
          focusNode: widget.focusNode,
          canRequestFocus: false,
          skipTraversal: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              margin: const EdgeInsets.all(16),
              elevation: 6,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    Text(
                      l10n.bookRepairedOffer(number),
                      style: theme.textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        FilledButton(
                          focusNode: _readFocus,
                          style: ButtonStyle(side: focusedBorder(theme.colorScheme.onSurface)),
                          onPressed: widget.onRead,
                          child: Text(l10n.bookRepairedRead(number)),
                        ),
                        FilledButton.tonal(
                          style: ButtonStyle(side: focusedBorder(theme.colorScheme.onSurface)),
                          onPressed: widget.onStay,
                          child: Text(l10n.bookRepairedStay),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
