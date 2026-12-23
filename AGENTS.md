# Working on Fladder without losing speed or behaviour

These rules come from the 0.13.1 optimisation work. Each one is there because breaking it made the app slower, or
because an optimisation that ignored it broke something.

## Before you say a change is done

1. `dart analyze lib test` reports nothing.
2. The tests pass (`test/widget_test.dart` already failed before this work):
   ```bash
   flutter test $(ls -d test/*/ test/*_test.dart | grep -vE 'benchmarks|widget_test')
   ```
3. If the change touches loading, a list, a poster, a button, the player or the JSON models, compare the benchmarks with
   the code before it. Run them alone on the machine, twice each, in both copies:
   ```bash
   git worktree add ../fladder-before COMMIT_BEFORE_THE_CHANGE
   (cd ../fladder-before && flutter pub get && flutter test -j 1 -r expanded test/benchmarks >> before.txt)
   flutter test -j 1 -r expanded test/benchmarks >> after.txt
   dart test/benchmarks/compare.dart ../fladder-before/before.txt after.txt
   ```
   `SLOWER` means more than 20 % and more than 1 ms: fix it, or say in the pull request why it is worth it.
4. A bug fix comes with a test in `test/regressions/` that fails without the fix. Run it once on the old code to be sure.

Times come from a debug build: use them to compare two versions, never as what a user sees.

## Limits checked by `test/regressions/performance_budget_test.dart`

They do not depend on the machine. A round trip is one answer the page waits for before it can ask for the next.

| Page | Round trips, 0.13.1 | Now | Limit | Requests, limit |
|---|--:|--:|--:|--:|
| Dashboard, first row | 8.2 | 5.1 | 5.6 | |
| Dashboard, complete | 14.3 | 6.2 | 6.6 | 26 |
| Series page | 8.1 | 1.1 | 1.6 | 8 |
| Movie page | 6.1 | 1.0 | 1.6 | 6 |
| Seerr page | | 1.0 | 1.6 | 6 |
| Library | 3.2 | 2.1 | 2.6 | 6 |

Also checked: at most 40 posters built when the dashboard opens (132 before), no request held up by the routine
connection check, no rebuild when a button is hovered again or when the audio queue's position moves.

Never raise a limit to make a test pass. Raise it only for a cost that was chosen, with the reason next to it; lower it
when a page gets faster.

## Loading data

- **Start requests together.** Only `await` one before starting another when it needs its answer. A new row or section
  joins the requests already running in parallel; it does not come after them.
- **Show each part when it arrives.** The first row never waits for the last one.
- **One failing must not lose the others.** With `.wait` or `Future.wait`, one error throws away every result: catch the
  errors of optional requests (see `_optional` in `seerr_details_provider.dart`).
- **A future awaited later gets `.ignore()` when it is created.** Otherwise its failure is an uncaught error. The later
  `await` still throws.
- **Parallel answers arrive in any order.** Write to the state as it is *after* the `await`, with `copyWith`. Rebuilding
  the model by hand drops the fields another request has just filled (the artist's favourite tracks were lost that way).
- **Never keep a value just because the screen already had it.** A status, a list of seasons or an availability comes
  from the fresh answer, even when that answer is empty.
- **Do not cut or skip a request to go faster** unless every case it served still works: a `limit` hid search results,
  and a condition on the library type removed "Next up" from mixed libraries.
- **Nothing the user waits for goes through the connection check.** It runs in the background, and must still be able to
  bring the app back online.

## Building the interface

- **Watch only what you show**: `provider.select(...)`. Never watch the whole `mediaPlaybackProvider`, which changes
  every second. But do watch everything you show: the audio queue needs the whole `playBackModel`, not only its item.
- **Long content is lazy**: `ListView.builder`, slivers. No `Column` or `shrinkWrap` for rows of posters.
- **Lazy rows must stay reachable with a remote.** Keep `KeepAliveChild` and the larger `scrollCacheExtent` on D-pad.
- **Hover and focus only repaint.** Use `FadeTransition` and the like on a controller that is kept, not a `setState` or a
  new animated widget on each hover. Mount what only shows on focus at the first focus.
- **Keep effects**: ripple, fades, outline, tooltips on long press. Make them cheaper instead of removing them.
- **In a post-frame callback or after an `await`, check `mounted` first.**
- **No heavy work in `build`**: sorting, grouping, parsing and regular expressions are done once, outside.

## Images and JSON

- **Ask the server for the size shown** (`sizedImageProvider`). Do not resize local files to a fixed width *and* height:
  it stretches them.
- **No `maxWidth`/`maxHeight` on `CachedNetworkImageProvider`**: our cache manager does not support it, and it fails.
- **The same image has the same cache key everywhere**, or it is downloaded again.
- **Large answers are decoded off the UI thread**, by the existing converters. Do not `jsonDecode` a page of items in a
  provider.
- **Ids are stable from one fetch to the next.** Never use `identityHashCode`: the player finds the chosen subtitle by
  its id.
