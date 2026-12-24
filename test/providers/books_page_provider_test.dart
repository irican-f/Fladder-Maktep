import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/models/views_model.dart';
import 'package:fladder/providers/books_page_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';

import '../regressions/support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> open(String user, {bool books = true}) async {
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance())],
    );
    addTearDown(container.dispose);
    // As at the start of the app.
    container.read(homeSettingsProvider.notifier).state = container.read(sharedUtilityProvider).homeSettings;
    container.read(userProvider.notifier).loginUser(benchAccount('http://server').copyWith(id: user));
    container.read(viewsProvider.notifier).state = ViewsModel(
      views: [
        ViewModel.createEmpty('films', CollectionType.movies),
        if (books) ViewModel.createEmpty('livres', CollectionType.books),
      ],
    );
    return container;
  }

  void set(ProviderContainer container, {bool booksPage = true, bool reopen = true}) => container
      .read(homeSettingsProvider.notifier)
      .update((value) => value.copyWith(booksPage: booksPage, reopenLastPage: reopen));

  setUp(() {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
  });

  test('both are off by default, also with the settings of an older version', () async {
    expect((HomeSettingsModel().booksPage, HomeSettingsModel().reopenLastPage), (false, false));
    final old = HomeSettingsModel.fromJson({'homeBanner': 'banner'});
    expect((old.booksPage, old.reopenLastPage), (false, false));
    final container = await open('bob');
    expect(container.read(showsBooksPageProvider), isFalse);
    container.read(lastPageIsBooksProvider.notifier).remember(true);
    expect(container.read(opensOnBooksProvider), isFalse);
  });

  test('the page needs the setting and a books library', () async {
    final container = await open('bob');
    set(container);
    expect(container.read(showsBooksPageProvider), isTrue);
    final without = await open('nina', books: false);
    expect(without.read(homeSettingsProvider).booksPage, isTrue);
    expect(without.read(showsBooksPageProvider), isFalse);
  });

  test('the last page is that of the device: another user opens on it too', () async {
    final bob = await open('bob');
    set(bob);
    expect(bob.read(opensOnBooksProvider), isFalse);
    bob.read(lastPageIsBooksProvider.notifier).remember(true);
    expect(bob.read(opensOnBooksProvider), isTrue);

    final nina = await open('nina');
    expect(nina.read(opensOnBooksProvider), isTrue);
    nina.read(lastPageIsBooksProvider.notifier).remember(false);
    expect((await open('bob')).read(opensOnBooksProvider), isFalse);
  });

  test('one of the two options off: the Accueil', () async {
    final container = await open('bob');
    container.read(lastPageIsBooksProvider.notifier).remember(true);
    for (final (booksPage, reopen, opens) in [(true, false, false), (false, true, false), (true, true, true)]) {
      set(container, booksPage: booksPage, reopen: reopen);
      expect(container.read(opensOnBooksProvider), opens);
    }
  });
}
