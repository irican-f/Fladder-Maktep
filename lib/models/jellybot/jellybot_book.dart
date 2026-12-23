import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';

bool isBookTitle(AddTitleDto title) => title.type == AddTitleType.book;

bool isBookAddition(AdditionDto addition) => addition.type == AddTitleType.book;

/// What the sites list and what the server has; the generated model keeps it untyped.
AddBookDto? bookOf(AddTitleDto title) => switch (title.book) {
  final AddBookDto book => book,
  final Map<String, dynamic> json => AddBookDto.fromJson(json),
  _ => null,
};

/// The language to show: French goes without saying.
BookLanguage? shownLanguageOf(AddBookDto book) => switch (BookLanguage.fromCode(book.language)) {
  BookLanguage.french => null,
  final language => language,
};

/// Whether what isn't counted is chapters: each site of [title] lists nothing else. Only admins get the sites.
bool listsOnlyChapters(AddTitleDto title, List<IProvider> providers) {
  final sites = {...?title.versions?.map((version) => version.providerId)}.nonNulls;
  return sites.isNotEmpty &&
      sites.every((id) {
        // Read as sent: the listings are words, which the generated enum doesn't know.
        final offers = providers.where((provider) => provider.id == id).firstOrNull?.offers;
        final listings = offers is Map ? offers['bookListings'] : null;
        return listings is List && listings.length == 1 && '${listings.single}'.toLowerCase() == 'chapters';
      });
}

/// Everything the sites list is on the server. Without a count to compare (a one-shot), being there is enough.
bool bookIsComplete(AddBookDto? book) =>
    book == null ||
    book.atLeast != true &&
        book.unknownContent != true &&
        (book.tomesOnServer ?? 0) >= (book.tomes ?? 0) &&
        (book.chaptersOnServer ?? 0) >= (book.chapters ?? 0);

/// Every release to send, so that one confirmation follows the series on each site.
List<String> bookReleaseRefsOf(AddTitleDto title) {
  final refs = bookOf(title)?.releaseRefs ?? const <String>[];
  return refs.isNotEmpty ? refs : [?title.best?.releaseRef];
}

/// The failure to show for a refused `POST /api/add/book`. It opens a page per site, so a gateway can give up first.
AddFlowFailure bookAddFailureFromStatus(int statusCode) => switch (statusCode) {
  408 || 504 => AddFlowFailure.timedOut,
  _ => addFlowFailureFromStatus(statusCode),
};
