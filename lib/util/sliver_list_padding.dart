import 'package:material_ui/material_ui.dart';

import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';

class DefaultSliverBottomPadding extends StatelessWidget {
  const DefaultSliverBottomPadding({super.key});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return (AdaptiveLayout.viewSizeOf(context) != ViewSize.phone)
        ? SliverPadding(padding: EdgeInsets.only(bottom: 60 + bottom))
        : SliverPadding(padding: EdgeInsets.only(bottom: 100 + bottom));
  }
}

class DefaultSliverTopBadding extends StatelessWidget {
  const DefaultSliverTopBadding({super.key});

  @override
  Widget build(BuildContext context) {
    return (AdaptiveLayout.viewSizeOf(context) == ViewSize.phone)
        ? const SliverToBoxAdapter()
        : SliverPadding(
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + AdaptiveLayout.of(context).statusBarHeight,
            ),
          );
  }
}
