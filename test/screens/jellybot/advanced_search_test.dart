import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/jellybot_search_provider.dart';
import 'package:fladder/screens/jellybot/widgets/provider_search_parts.dart';

class _Api extends JellybotApi {
  final Future<http.Response> Function(http.Request) answer;
  _Api(this.answer);

  @override
  Jellybot build() => Jellybot.create(baseUrl: Uri.parse('http://jellybot.test'), httpClient: MockClient(answer));
}

void main() {
  testWidgets('"Aucun résultat" waits for the end of the search, also of the second of two', (tester) async {
    final answers = <Completer<http.Response>>[];
    late WidgetRef ref;
    late JellybotSearchController search;
    // As the page does: on its first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      search = ref.read(jellybotSearchControllerProvider.notifier)
        ..setQuery('dune')
        ..setAllProviders(true);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jellybotApiProvider.overrideWith(
            () => _Api((_) {
              answers.add(Completer());
              return answers.last.future;
            }),
          ),
          jellybotProvidersProvider.overrideWith((ref) async => [const IProvider(id: 'w', displayName: 'Wawacity')]),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, r, _) {
              ref = r;
              return CustomScrollView(
                slivers: [ProviderSearchResults(hasQuery: true, onCategoryTap: (_) {}, onAdd: (_) {})],
              );
            },
          ),
        ),
      ),
    );
    http.Response nothing() => http.Response('{"items":[]}', 200, headers: {'content-type': 'application/json'});
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      expect(find.text('Aucun résultat'), findsNothing);
    }
    unawaited(search.search());
    await tester.pump();
    answers.first.complete(nothing());
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      expect(find.text('Aucun résultat'), findsNothing);
    }
    for (final answer in answers.skip(1)) {
      answer.complete(nothing());
    }
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    expect(answers, hasLength(2));
    expect(find.text('Aucun résultat'), findsOneWidget);
  });
}
