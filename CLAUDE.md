# Ciné Maktep (fork of Fladder)

A Jellyfin client in Flutter for one private server and a small group of users, mostly on Android TV, Windows and web, mostly in French. The product direction is in `PRODUCT.md`: from launch to playback without help, everything reachable with a remote.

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
- Loading, lists, posters, buttons, the player, JSON models, sync database: use the `optimization` skill (`.claude/skills/optimization/`) before you change them. The page budgets in `test/regressions/` must stay green.

**Servers**
- No package holds an address of ours, so that the app can go to the stores: `baseUrl` stays null in `config/config.json`, users type it or open a sign-in link, and the web container sets its own (`BASE_URL`). Test against a local server, never against `jellyfin.maktep.fr`: put its addresses in the git-ignored `config/config.local.json` and run with `--dart-define-from-file=config/config.local.json`. Release builds ignore it. Read the address before you sign in.
- Nothing about JellyBot (address, access tokens) goes into the app: the JellyMaktep plugin gives it to signed-in users, and `hasJellybotProvider` says whether there is one. Everything about JellyBot asks it first. `tools/package_secrets.dart` refuses a package that holds any of it.

## Before you say it is done

Analyze is clean, the tests pass, our own changed files are formatted (not those from Fladder), and the screen was seen running, with the remote if TV can show it. Say what you did not check.
