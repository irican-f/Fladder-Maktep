# Personal reviews and "Ma note" sort: design

Date: 2026-12-16. Status: agreed in conversation, written up for approval.

## Intent

Users rate the titles they watched and, optionally, write a few words, so they can remember what they
thought and find their favourites again. Later the same reviews feed friend recommendations (a friend
system is a planned, separate project). Cine Maktep has no way to rate anything today, and Jellyfin's own
web UI has none either, so this is "rate, then sort and filter by it", not only a sort.

This is the first feature of our own Jellyfin plugin, **JellyMaktep**, which will later also hold settings
sync and the friend system.

## Goals

- **Score:** whole points from 1 to 10, the IMDb/MAL scale, so a user's score sits next to IMDb/MAL on the
  same scale. Optional comment.
- **Movies and series only.** A series is rated as a whole; episodes, seasons and other types cannot be
  rated.
- **Private:** only the author sees their reviews. Friends will see them once the friend system exists;
  nothing is shared before that.
- **Details page (movies, series):** a "☆ Noter" button in the action row, next to ♡ and ✓. It opens a
  sheet: 1-10 row (1-4 red, 5-6 yellow, 7-10 green), comment box, "Enregistrer", and "Supprimer" when a
  review exists. Once rated the button shows "★ 8". On TV: same sheet, left/right on the remote picks the
  score.
- **"Mes critiques" page:** its own destination in the side rail (a new `HomeTabs` entry next to JellyBot,
  user decision), shown only when the plugin is installed; it does not depend on JellyBot being
  configured. On phones it follows the same navigation pattern as the other rail destinations. Each row: poster,
  title, type · year · when reviewed, "★ 8", first line of the comment (or "Pas de commentaire"). Two
  orders: "Récentes" (default) and "Meilleures notes". Tap opens the details page, editing happens there.
- **Libraries:** a "Ma note" sort (my score high to low by default, unrated titles last), and two filters,
  "Notés par moi" and "Pas encore notés". In the "Ma note" sort the poster line is
  `★ 9 • [IMDb] 8.3`: my score first, then the main score (MAL when the title has one), following the
  rating-sort pattern approved for the ratings feature.
- Mockup: `.superpowers/brainstorm/1085-1797371136/content/reviews.html`.

## Non-goals

- Rating episodes or seasons. No half points.
- A prompt after watching. **Rejected by the user** as intrusive and spammy; anti-goal, see below.
- Anything shared: friends, public reviews, a per-review privacy toggle.
- Filters for liked/disliked (the score already says it).

## Anti-goals

- No nagging: the app never asks for a rating on its own (no card after playback, no reminders).
- A review must never be visible to another user, admins included, through the app or the plugin API.
  (User decision: the **score** mirrored into Jellyfin user data may be read by a Jellyfin admin through
  Jellyfin's own API; that is accepted. The **comment** never leaves the plugin.)
- A server without the plugin looks exactly like today: no "Noter" button, no "Mes critiques" entry, no
  "Ma note" sort or filters, no errors.

## Constraints

- Production Jellyfin is **12.1.0** (`cine.maktep.fr`). The plugin targets **Jellyfin 12 only**. The local
  test server is the Jellyfin 12 instance at `P:/Temp/Jellyfin12` (port 8097, users `fladder`/`fladder`
  admin and `fladder2`/`fladder2`); move its image to 12.1 for testing if needed.
- Jellyfin plugin installation needs a **public** repository URL serving a `manifest.json` and release zips.
- Cine Maktep rules: Riverpod generated providers, `FladderSnack` for feedback, strings only in `app_en.arb`
  and `app_fr.arb`, minimal diff against upstream (no reformatting of upstream files), no new test
  dependencies, `fvm flutter`.

## Approaches considered

| | Approach | Trade-off |
|---|---|---|
| **A** | **Own Jellyfin plugin, reviews stored by the plugin** | **Sees the library and users directly; home of friends later; new C# repo built per Jellyfin major** |
| B | JellyBot table + endpoints | Existing infra and generated client, but every library question goes through Jellyfin's API, and reviews would need JellyBot (TV builds can run without it) |
| C | Jellyfin only: score in user data, comment in DisplayPreferences, list from Moonbase | No server code, but comments stored per user are a dead end for friends, and "not rated" is hard |

**Picked: A**, by the user. Moonbase's `/Moonfin/UserRatings/Mine` is not used.

## How it works

### The plugin: JellyMaktep

- **Repo:** `Z:/Projets/jellymaktep`, public GitHub repo `irican-f/jellymaktep`. Contains the plugin
  source, a `manifest.json` at the root (the URL users add in Jellyfin: Dashboard → Plugins →
  Repositories), and GitHub releases carrying the plugin zip. Name in Jellyfin: "JellyMaktep".
- **Moonbase as a guide** (GPL-3, clone at the scratchpad or GitHub `Moonfin-Client/Plugin`): its
  `Jellyfin/backend` shows plugin layout, controller auth (`[Authorize]`, user id from claims), user data
  access and `manifest.json`/release packaging.
- **Storage:** one JSON file per user in the plugin's data folder,
  `reviews/<userId>.json`: `[{key, itemId, providerIds, score, comment, createdAt, updatedAt}]`, written
  atomically (write temp file, then rename). No database. *(Ceiling: fine for thousands of reviews per
  user; move to SQLite if friends' queries need it.)*
- **Reviews survive a file replacement (my call, from the builder check).** Jellyfin derives item ids from
  the file path, and JellyBot replaces files when it picks a better release, which gives the title a new
  id. So a review is keyed by the title's provider id (`tmdb:<id>`, else `imdb:<id>`, else the item id as a
  last resort), with the last known `itemId` kept as a hint. Lookups resolve the key to the current item
  (by provider id among movies/series) and refresh the stored `itemId`. This is also the key friends will
  match on later.
- **Mirror into Jellyfin:** saving a review also sets the user's Jellyfin user data for the item:
  `Rating = score`, `Likes = true` for 7-10, `false` for 1-4, `null` for 5-6. Deleting clears both. So
  Moonbase and other apps see the same rating. The plugin's file stays the source of truth.
- **Endpoints** (all `[Authorize]`, always the calling user, never a user id from the request):
  - `GET /JellyMaktep/Reviews/{itemId}`: my review, or 404.
  - `PUT /JellyMaktep/Reviews/{itemId}` body `{score: 1-10, comment?: string ≤ 2000 chars}`: create or
    update. 400 for a bad score, an item that is not a movie or series, or one the user cannot access.
  - `DELETE /JellyMaktep/Reviews/{itemId}`.
  - `GET /JellyMaktep/Reviews?order=recent|score&startIndex&limit`: my reviews, paged, with `totalCount`.
    Reviews whose item no longer exists or is no longer accessible are skipped (kept on disk).
  - `GET /JellyMaktep/Reviews/Ids`: every current item id I rated with its score, ordered by score then
    title; used for the library sort and filters. Small: ids and scores only.
- The repo `irican-f/jellymaktep` is created and pushed by us, public, at the start of the build (the
  user asked for it; the "never push" rule is about plex-bot only).
- Shows up in Jellyfin's `/api-docs/openapi.json` (as Moonbase's routes do), so the Dart client can be
  generated; hand-written is acceptable if generation drags in too much.

### The app: Cine Maktep

- **Plugin detection:** the app checks the plugin once per session (e.g. `GET /JellyMaktep/Reviews/Ids`
  answering 200). If it is missing, every review UI is hidden.
- **Details page:** "Noter" button and sheet (see Goals) on movie and series details, wired to GET/PUT/
  DELETE. Saving shows a `FladderSnack`.
- **Mes critiques:** a new routable `*_page.dart` under the side menu; the plugin list gives ids, the app
  fetches the items through Jellyfin's `/Items?ids=` and keeps the plugin's order.
- **Where "Ma note" and the two filters appear (my call, from the builder check):** only in views backed
  by a single library (the Films, Séries, Animés tabs and a library opened on its own). They are hidden in
  the merged "Tout" tab, folder/collection mode and group-by, which page several sources at once; that can
  come later if users ask.
- **Existing ratings (my call):** none to import. Nobody can rate in Cine Maktep or Jellyfin's web UI today,
  and Moonbase's `/Moonfin/UserRatings` only reads. A score another app writes into Jellyfin user data later
  is not synced back; the plugin's file is the source of truth and the next save from Cine Maktep wins.
- **"Ma note" sort and the two filters** must keep the library's other filters working (genres, played,
  etc.). Approach: the app gets my rated ids from `/JellyMaktep/Reviews/Ids` (ordered by score), then
  - rated part: Jellyfin `/Items` with `ids=<a chunk of rated ids>` plus the current filters, chunk by
    chunk in score order (keeps the global order; filters drop some);
  - unrated part ("Ma note" tail and "Pas encore notés"): Jellyfin `/Items` with
    `excludeItemIds=<all rated ids>` plus the current filters, sorted by name.
  **Superseded (user's call):** `excludeItemIds` fails with HTTP 414 above ~244 ids on Jellyfin 12.1, and
  any id list in a URL plus a second round trip per page is the wrong shape. Final design: one plugin
  endpoint `GET /JellyMaktep/Items` that takes Jellyfin's own `/Items` parameters plus
  `reviewFilter=rated|unrated` and `sortBy=MyScore`, runs Jellyfin's internal query in-process with the
  caller's reviewed ids in memory, pages server-side and returns full items in `/Items` format. The app
  calls it instead of `/Items` when "Ma note" or a review filter is active; no ids travel in URLs.
  `/Reviews/Unrated` is removed; `/Reviews/Ids` stays for the poster line and the details button.
- **Also from the live test (Jellyfin 12.1):** `Likes` is derived by Jellyfin from `Rating` (≥ 6.5), and
  setting `Likes` overwrites `Rating`; the plugin writes `Rating` only, so 7-10 read as liked and 1-6 as
  not liked. Plugin responses are PascalCase.
- **Poster line** in the "Ma note" sort: `★ 9 • [IMDb] 8.3` using the ratings feature's logo widget
  (`ratings_section.dart`, on branch `feat/moonbase-ratings`). If that branch is not merged yet, show
  `★ 9` alone and add the main score when it is.
- Strings in `app_en.arb` / `app_fr.arb`: "Noter", "Ta note", "Mes critiques", "Ma note", "Notés par moi",
  "Pas encore notés", "Récentes", "Meilleures notes", "Pas de commentaire", "Visible seulement par toi".

## Left to the builder

- Plugin internals: project layout, how user data is written, where the file lock lives, how a deleted or
  inaccessible item is detected.
- Generated vs hand-written Dart client.
- Exact sheet, button and list styling, within the mockup and the app's existing widgets.
- Tests: plugin unit tests for score validation, the Likes mapping and the per-user isolation; app
  pure-logic tests for chunk ordering and the poster line. No new test dependencies in the app.
- The GitHub Actions build/release workflow for the plugin zip and `manifest.json` checksum.

## Wider plan (for context)

0. Moonbase on the test server → 1. ratings (done, branch `feat/moonbase-ratings`) → **2. personal reviews
and "Ma note" sort (this doc, our plugin)** → 3. server messages and broadcasts → 4. anime badges → 5. rows
from outside lists → 7. our plugin: settings sync, then friends. (PIN on the server: dropped by the user,
2026-12-16.)
