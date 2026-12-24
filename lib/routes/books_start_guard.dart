import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/books_page_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';

/// The app opens, or an account signs in: on Livres instead of the Accueil when it was the last of the two shown and
/// the setting asks for it. A link to another page never comes here, nor does the Accueil once a page is open.
class BooksStartGuard extends AutoRouteGuard {
  final WidgetRef ref;
  const BooksStartGuard({required this.ref});

  @override
  void onNavigation(NavigationResolver resolver, StackRouter router) {
    if (resolver.routeName != DashboardRoute.name || router.stack.isNotEmpty || !ref.read(opensOnBooksProvider)) {
      return resolver.next(true);
    }
    resolver.next(false);
    router.replaceAll([const BooksHomeRoute()]);
  }
}
