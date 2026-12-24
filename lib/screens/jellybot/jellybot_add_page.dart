import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/providers/jellybot_tab_provider.dart';
import 'package:fladder/screens/jellybot/widgets/jellybot_add_view.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/router_extension.dart';

/// The Ajouter tab on its own, pushed over the library search by "Ajouter « X »" so Back returns to the search.
@RoutePage()
class JellybotAddPage extends ConsumerWidget {
  final String? query;

  /// Opens on the books tab.
  final bool books;
  const JellybotAddPage({@QueryParam('query') this.query, @QueryParam('books') this.books = false, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return NestedScaffold(
      body: Padding(
        padding: AdaptiveLayout.adaptivePadding(context).copyWith(top: MediaQuery.paddingOf(context).top + 8),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: JellybotAddView(
            initialQuery: query,
            initialTab: books ? AddSearchTab.books : AddSearchTab.all,
            leading: AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad ? null : context.router.backButton(),
            onViewMyAdds: () {
              ref.read(jellybotActiveTabProvider.notifier).select(JellybotTab.myAdds);
              context.router.navigate(const JellybotRoute());
            },
          ),
        ),
      ),
    );
  }
}
