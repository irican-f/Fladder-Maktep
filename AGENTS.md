# Ciné Maktep (fork of Fladder)

A Jellyfin client in Flutter for one private server and a small group of users, mostly on Android TV, Windows and web, mostly in French. The product direction: from launch to playback without help, everything reachable with a remote.

- `origin` is our fork, `upstream` is DonutWare/Fladder. `maktep` is our main branch: start work from it. `develop` follows upstream and is only for upstream pull requests.
- **Keep the diff with upstream small.** In a file that comes from Fladder, make the smallest edit that works and never run the formatter on it: the lines you did not change stay as they are. Put our code in our own files; `dart format` is for those.

## Commands

The SDK is pinned in `.fvmrc`: always `fvm flutter` and `fvm dart`. A bare `dart` can hit another SDK and hang.

```bash
fvm flutter pub get
fvm flutter run --flavor development            # Android needs a flavor: development (.dev, installs beside) or production
fvm flutter build apk --debug --flavor development
fvm flutter analyze                             # CI fails on any info
fvm dart format -l 120 <our own files you changed>  # never a file that comes from Fladder, never the whole tree
fvm flutter test test/path/to/foo_test.dart
fvm flutter test                                # test/widget_test.dart is the starter template and always fails

# After editing an annotated file (Riverpod, Freezed, Drift, auto_route, dart_mappable, Swagger)
fvm flutter pub run build_runner build --delete-conflicting-outputs
fvm flutter gen-l10n                            # after editing an .arb file
```

Releases go through `tools/release_manager.dart`, TV web builds through `tools/build_tv.dart`.

Skills are in `.claude/skills/<name>/SKILL.md`: read the file if your tool does not load them.

## Where things are

| You need | Look in |
|---|---|
| Startup, values ready before the first frame | `lib/bootstrap/app_bootstrap.dart`, injected as overrides in `lib/main.dart` |
| State | `lib/providers/`, generated Riverpod |
| Routes | `lib/routes/auto_router.dart`; routable files must be named `*_screen.dart` or `*_page.dart` |
| Jellyfin and JellyBot clients | `lib/jellyfin/`, generated from `swagger/*.json` |
| Seerr | `lib/seerr/`, `lib/providers/seerr*` |
| Adding titles, Mes ajouts, notifications (JellyBot) | `lib/screens/jellybot/`, `lib/providers/jellybot_*`, `lib/background/` |
| Books: readers, series page, progress | `lib/screens/book_viewer/`, `lib/screens/epub_reader/`, `lib/util/books/`, `lib/models/books/` |
| Offline downloads, films and books | `lib/providers/sync_provider.dart`, `lib/providers/sync/`, `lib/models/syncing/` (Drift, background_downloader) |
| Players | `lib/wrappers/`: media_kit (pinned to forks in `dependency_overrides`) or the native Android player on TV |
| Watching together | `lib/providers/syncplay/`, notes in `docs/syncplay-implementation.md` |
| Native bridge | `pigeons/`, generated Dart in `lib/src/` |
| Phone, desktop or TV layout | `AdaptiveLayout` in `lib/util/adaptive_layout/`, not `MediaQuery` |

Two other repositories work with the app: JellyBot (`plex-bot`, .NET, finds and downloads) and JellyMaktep (a Jellyfin plugin: reviews, friends, notifications). The app must keep working against older versions of both.

## Rules

**Code**
- New state is a generated provider (`@riverpod`). No `StateProvider`, `StateNotifierProvider` or `ChangeNotifierProvider`.
- Never edit generated files: `*.g.dart`, `*.gr.dart`, `*.freezed.dart`, `lib/jellyfin/`, `lib/l10n/generated/`. Change the source and generate again. They are committed.
- `package:fladder/...` imports, braces on every `if`, small private widget classes instead of `_buildX()` methods, `log` instead of `print`.
- Commands and states that cross to native code are Pigeon enums, never strings.
- No new test dependency. Put logic in pure functions and test those; `test/providers/` shows how.

**Interface**
- Short messages: `FladderSnack.show(message, context: context)`. Remote images: `FladderImage`. Pull to refresh: `PullToRefresh`.
- **On TV every `InkWell` and `ListTile` takes the focus, even disabled.** Use `TvFocusCard` or `ExcludeFocus`, and go through each new screen with the arrows, OK and Back.
- Strings go in `lib/l10n/app_en.arb` and `app_fr.arb` only; Weblate does the other languages. French says "vous", "Ajouter" and "Mes ajouts", never "Demander".
- Limits, delays and retry counts are settings with a default, not constants.

**SyncPlay**
- Its state follows the player's streams, not interface callbacks, and lives in providers.
- Say so when a user asks to play while the group is still synchronising.
- Test joining again, a group stuck on pause and a member out of sync.

**Speed**
- Loading, lists, posters, buttons, the player, JSON models, sync database: use the `optimization` skill (`.claude/skills/optimization/`) before you change them. The page budgets in `test/regressions/` must stay green. The rules are under "Speed" below.

**Servers**
- No package holds an address of ours, so that the app can go to the stores: `baseUrl` stays null in `config/config.json`, users type it or open a sign-in link, and the web container sets its own (`BASE_URL`). Test against a local server, never against the live one: put its addresses in the git-ignored `config/config.local.json` and run with `--dart-define-from-file=config/config.local.json`. Release builds ignore it. Read the address before you sign in.
- Nothing about JellyBot (address, access tokens) goes into the app: the JellyMaktep plugin gives it to signed-in users, and `hasJellybotProvider` says whether there is one. Everything about JellyBot asks it first. `tools/package_secrets.dart` refuses a package that holds any of it.

## Before you say it is done

1. `fvm flutter analyze` is clean.
2. The tests pass (`test/widget_test.dart` always fails):
   ```bash
   fvm flutter test $(ls -d test/*/ test/*_test.dart | grep -vE 'benchmarks|widget_test')
   ```
3. Our own changed files are formatted, not those from Fladder.
4. The screen was seen running, with the remote if TV can show it.
5. If the change touches loading, a list, a poster, a button, the player or the JSON models, compare the benchmarks with
   the code before it. Run them alone on the machine, twice each, in both copies:
   ```bash
   git worktree add ../fladder-before COMMIT_BEFORE_THE_CHANGE
   (cd ../fladder-before && fvm flutter pub get && fvm flutter test -j 1 -r expanded test/benchmarks >> before.txt)
   fvm flutter test -j 1 -r expanded test/benchmarks >> after.txt
   fvm dart test/benchmarks/compare.dart ../fladder-before/before.txt after.txt
   ```
   `SLOWER` means more than 20 % and more than 1 ms: fix it, or say in the pull request why it is worth it. Times come
   from a debug build: use them to compare two versions, never as what a user sees.
6. A bug fix comes with a test in `test/regressions/` that fails without the fix. Run it once on the old code to be sure.

Say what you did not check.

## Speed

These rules come from the 0.13.1 optimisation work. Each one is there because breaking it made the app slower, or
because an optimisation that ignored it broke something.

### Limits checked by `test/regressions/performance_budget_test.dart`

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

### Loading data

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

### Building the interface

- **Watch only what you show**: `provider.select(...)`. Never watch the whole `mediaPlaybackProvider`, which changes
  every second. But do watch everything you show: the audio queue needs the whole `playBackModel`, not only its item.
- **Long content is lazy**: `ListView.builder`, slivers. No `Column` or `shrinkWrap` for rows of posters.
- **Lazy rows must stay reachable with a remote.** Keep `KeepAliveChild` and the larger `scrollCacheExtent` on D-pad.
- **Hover and focus only repaint.** Use `FadeTransition` and the like on a controller that is kept, not a `setState` or a
  new animated widget on each hover. Mount what only shows on focus at the first focus.
- **Keep effects**: ripple, fades, outline, tooltips on long press. Make them cheaper instead of removing them.
- **In a post-frame callback or after an `await`, check `mounted` first.**
- **No heavy work in `build`**: sorting, grouping, parsing and regular expressions are done once, outside.

### Images and JSON

- **Ask the server for the size shown** (`sizedImageProvider`). Do not resize local files to a fixed width *and* height:
  it stretches them.
- **No `maxWidth`/`maxHeight` on `CachedNetworkImageProvider`**: our cache manager does not support it, and it fails.
- **The same image has the same cache key everywhere**, or it is downloaded again.
- **Large answers are decoded off the UI thread**, by the existing converters. Do not `jsonDecode` a page of items in a
  provider.
- **Ids are stable from one fetch to the next.** Never use `identityHashCode`: the player finds the chosen subtitle by
  its id.
