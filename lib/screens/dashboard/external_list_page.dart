import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/external_list_provider.dart';
import 'package:fladder/screens/dashboard/external_list_row.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/router_extension.dart';

/// The whole list as a grid, same states as the row.
@RoutePage()
class ExternalListPage extends ConsumerWidget {
  final String section;
  const ExternalListPage({@QueryParam('section') this.section = '', super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sorting = DashboardSorting.values.firstWhere((value) => value.name == section);
    final entries = ref.watch(externalListProvider(sorting));
    return NestedScaffold(
      body: Padding(
        padding: AdaptiveLayout.adaptivePadding(context).copyWith(top: MediaQuery.paddingOf(context).top + 8),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            leading: AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad ? null : context.router.backButton(),
            title: Text(sorting.label(context)),
          ),
          body: switch (entries) {
            AsyncValue(:final value?) => GridView.builder(
              padding: const EdgeInsets.only(bottom: 32),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 160,
                childAspectRatio: 2 / 3.6,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemCount: value.length,
              itemBuilder: (context, index) => ExternalPosterCard(entry: value[index], autofocus: index == 0),
            ),
            AsyncValue(:final error?) => Center(child: Text('$error')),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ),
    );
  }
}
