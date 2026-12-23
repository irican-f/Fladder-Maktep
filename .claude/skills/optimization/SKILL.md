---
name: optimization
description: Use when making Fladder / Ciné Maktep faster or changing code on a hot path - slow page, waterfall of requests, jank, too many rebuilds, posters, lists, focus buttons, player ticks, JSON models, sync database, startup, memory - or when a test in test/regressions/performance_budget_test.dart or a benchmark gets worse.
---

# Optimization

**Count first, change second, count again.** A gain without a figure is not a gain, and a faster app that lost a behaviour is a regression.

What costs users time is **round trips**: answers the page waits for one after the other. They do not depend on the machine, so they come before milliseconds.

## The loop

1. **Baseline.** Commit or note the starting commit, then get its figures (tools below). No figure exists for this page? Write its budget test first: it is the baseline.
2. **Find the cost** in this order: requests in a row, requests in total, widgets built, rebuilds, work on the UI thread.
3. **One change, one commit.** Each can be taken back alone.
4. **Count again** with the same tool. No gain: take the change out.
5. **Look for what broke** (table below), and add a test in `test/regressions/` that fails on the old code for each bug fixed.
6. **Lock it.** Set the page's budget just above the new figure.

Short on time? Do fewer changes, not fewer steps: one change with its budget test is ready to ship, four without figures are not.

## Tools

| Need | Use |
|---|---|
| Round trips and requests of a page | `measure(...)` in `test/regressions/performance_budget_test.dart`, with `FakeJellyfinServer` (`setAnswer`, `setFailing`, `setLatency`, `takeRequestCount`), `await benchContainer()`, `benchAccount(server.url)` |
| Widgets built | the "only builds the posters near the screen" test there |
| Times before and after | `test/benchmarks/`, then `compare.dart` |

```bash
git worktree add ../fladder-before <starting commit>
(cd ../fladder-before && fvm flutter pub get && fvm flutter test -j 1 -r expanded test/benchmarks >> before.txt)
fvm flutter test -j 1 -r expanded test/benchmarks >> after.txt
fvm dart test/benchmarks/compare.dart ../fladder-before/before.txt after.txt
```

Alone on the machine, twice in each copy. `SLOWER` = more than 20 % and more than 1 ms. These are debug times: compare two versions with them, never quote them as what a user sees. Smoothness and memory are measured on a device in profile mode.

A budget test for a new page:

```dart
test('author page', () async {
  final result = await measure(prepare: (container) => load(container, 'Author1'), (container, firstShown) async {
    final provider = authorDetailsProvider(item!.id);
    container.listen(provider, (_, next) {
      if (next?.books.isNotEmpty == true) firstShown();
    });
    await container.read(provider.notifier).fetchDetails(item!);
  });
  expect(result.all, lessThan(1.6)); // round trips
  expect(result.requests, lessThanOrEqualTo(4));
});
```

Raise a limit only for a cost that was chosen, with the reason beside it. Lower it when the page gets faster.

## What works here, and what it broke before

| Do | Keep it safe |
|---|---|
| Start every request together; `await` one first only when the next needs its answer | Optional ones go through `_optional(future, fallback)` as in `seerr_details_provider.dart`; with a bare `Future.wait` one error loses all |
| Create a future early, await it later | `.ignore()` at creation, or its failure is an uncaught error |
| Show each part as it arrives | After each `await`, write with `state.copyWith` on the state of that moment; a model built by hand drops what another answer just filled |
| Keep old content on screen while refreshing | A status, a list of seasons or an availability takes the fresh answer, **even empty or failed**: write the fallback, never leave the old one |
| Ask for less | Only after searching every reader of the field, limit or request you remove; a `limit` once hid search results, a skipped request removed "Next up" |
| Build rows lazily (`ListView.builder`, slivers) | Wrap each as `KeepAliveChild(row)` and, on D-pad, set `scrollCacheExtent: ScrollCacheExtent.viewport(1.5)`, or the remote can't reach the next row |
| `select` on what is shown | Watch all that is shown: the audio queue needs the whole `playBackModel` |
| Hover and focus only repaint: one kept controller, `FadeTransition` | Ripples, fades, outlines and tooltips stay; make them cheaper |
| Images at the size shown: `sizedImageProvider` | Same cache key everywhere; no fixed width *and* height on local files; no `maxWidth`/`maxHeight` on `CachedNetworkImageProvider` |
| Large JSON decoded off the UI thread, by the existing converters | Ids stay the same between two fetches: never `identityHashCode` |
| Sorting, grouping, parsing outside `build` | |
| Sync database: indexes, one statement for many rows | One write for a list, and none when nothing changed |
| Connection check in the background | It must still bring the app back online |

After an `await` or in a post-frame callback, check `mounted`.

## The report

In this order: a table with **before, after and limit** for each figure; what changed; what was tried and taken out; what behaves differently; what was not checked (TV remote, real phone, server down). If a figure is missing, the work is not finished: say "not measured, not ready" instead of listing it as done.
