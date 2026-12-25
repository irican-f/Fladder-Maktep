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

/// The language of a book to add, or null when it is not known: nothing is said then, rather than a guess.
BookLanguage? bookLanguageOf(AddTitleDto title) => BookLanguage.fromCode(bookOf(title)?.language);

/// The language of a book in Mes ajouts, as [bookLanguageOf].
BookLanguage? additionLanguageOf(AdditionDto addition) =>
    isBookAddition(addition) ? BookLanguage.fromCode(addition.language) : null;

/// How many of [titles] are in each language. Empty when none says its own: an older JellyBot.
Map<BookLanguage, int> bookLanguagesOf(Iterable<AddTitleDto> titles) {
  final counts = <BookLanguage, int>{};
  for (final title in titles) {
    if (bookLanguageOf(title) case final language?) {
      counts[language] = (counts[language] ?? 0) + 1;
    }
  }
  return counts;
}

/// [title] without its "(EN)" where [language] is shown beside it. For display only: JellyBot gets the title as it came.
String titleBesideLanguage(String? title, BookLanguage? language) =>
    language == null ? title ?? '' : BookLanguage.withoutMark(title ?? '');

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
