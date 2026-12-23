import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/external_list.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';
import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/models/jellybot/jellybot_addition.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';

void main() {
  AddTitleDto book({bool onServer = false, bool followed = false, List<String> refs = const ['r1.a', 'r1.b']}) =>
      AddTitleDto.fromJson({
        'key': 'book:anilist:30013',
        'type': 'book',
        'title': 'One Piece',
        'onServer': onServer,
        'jellyfinItemId': onServer ? 'abc' : null,
        'book': {'novel': false, 'tomes': 12, 'chapters': 3, 'followed': followed, 'releaseRefs': refs},
        'best': {'releaseRef': 'r1.best'},
      });

  test('reads the untyped book of a search result', () {
    expect(bookOf(book())?.tomes, 12);
    expect(bookOf(const AddTitleDto(type: AddTitleType.movie)), isNull);
    expect(mediaCategoryOf(book().type), MediaCategory.book);
  });

  test('card: a book on the server can still be added, a followed one cannot', () {
    expect(addCardActionsOf(book()), const AddCardActions(canAdd: true, canWatch: false, available: false));
    // Some of it only: not "Déjà disponible".
    expect(
      addCardActionsOf(book(onServer: true)),
      const AddCardActions(canAdd: true, canWatch: true, available: false),
    );
    expect(
      addCardActionsOf(book(onServer: true, followed: true)),
      const AddCardActions(canAdd: false, canWatch: true, available: false),
    );
  });

  test('a book is complete when everything listed is on the server', () {
    expect(bookIsComplete(const AddBookDto(tomes: 12, chapters: 3, tomesOnServer: 3)), isFalse);
    expect(bookIsComplete(const AddBookDto(tomes: 12, chapters: 3, tomesOnServer: 12)), isFalse);
    expect(bookIsComplete(const AddBookDto(tomes: 12, chapters: 3, tomesOnServer: 12, chaptersOnServer: 3)), isTrue);
    expect(bookIsComplete(const AddBookDto(tomes: 12, atLeast: true, tomesOnServer: 12)), isFalse);
    expect(bookIsComplete(const AddBookDto(tomes: 0, unknownContent: true)), isFalse);
    // A one-shot has no count.
    expect(bookIsComplete(const AddBookDto(tomes: 0, chapters: 0)), isTrue);
  });

  test('one confirmation sends every release', () {
    expect(bookReleaseRefsOf(book()), ['r1.a', 'r1.b']);
    expect(bookReleaseRefsOf(book(refs: const [])), ['r1.best']);
    expect(bookReleaseRefsOf(const AddTitleDto(type: AddTitleType.book)), isEmpty);
  });

  test('refusals', () {
    expect(bookAddFailureFromStatus(409), AddFlowFailure.alreadyAdded);
    expect(bookAddFailureFromStatus(400), AddFlowFailure.extractionFailed);
    expect(bookAddFailureFromStatus(504), AddFlowFailure.timedOut);
    expect(bookAddFailureFromStatus(502), AddFlowFailure.network);
  });

  test('Mes ajouts: a ready book counts while something new downloads or just arrived', () {
    final now = DateTime(2026, 12, 23, 12);
    AdditionDto addition({bool downloading = false, required DateTime readyAt}) => AdditionDto(
      type: AddTitleType.book,
      state: AdditionState.ready,
      newEpisodeDownloading: downloading,
      readyAt: readyAt,
    );
    final old = now.subtract(const Duration(days: 5));
    expect(countsInMyAddsBadge(addition(readyAt: old), now), isFalse);
    expect(countsInMyAddsBadge(addition(readyAt: old, downloading: true), now), isTrue);
    expect(countsInMyAddsBadge(addition(readyAt: now.subtract(const Duration(hours: 3))), now), isTrue);
  });

  test('a book being added does not mark the series of the same title on the home rows', () {
    const item = ExternalListItem(name: 'One Piece', type: 'Series');
    const manga = AdditionDto(title: 'One Piece', type: AddTitleType.book, state: AdditionState.waiting);
    expect(isAddingTitle(manga, item), isFalse);
    expect(isAddingTitle(manga.copyWith(type: AddTitleType.anime), item), isTrue);
  });
}
