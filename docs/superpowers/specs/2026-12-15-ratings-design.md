# More rating sources: design

Date: 2026-12-15. Status: approved in conversation, waiting for review of this write-up.

## Intent

Users judge a title at a glance by the score they trust: IMDb for movies and series, MyAnimeList for anime.
Today Cine Maktep shows a score only when a library is sorted by rating, and only Jellyfin's community
star and critics' tomato. This feature puts the trusted score on every poster and every source on the
details page.

It is the first of the features taken from Moonbase (see "Wider plan" below), so it also sets up the
Moonbase client the later features reuse.

## Goals

- **Posters (revised by the user after the smoke test: "too much" everywhere):** no score by default,
  the line stays the year as today, and no ratings are fetched for posters. Main score = MAL when the
  title has a MAL score, IMDb otherwise.
- **Sorting by a rating (final, user's call):** only then does the poster show the main score, and the
  Jellyfin community star is dropped from posters: community sort `IMDb 8.3 • 🍅 100 %`, critics sort
  `🍅 100 %  • IMDb 8.3` (year hidden in those two sorts). "IMDb"/"MAL" is drawn with the same logo as
  the details-page chips, 14px, without the chip background (approved live). The lines below are
  superseded:
  `IMDb 7.8 · 🍅 92%` (critics) or `IMDb 7.8 · ★ 7.9` (community).
- **Details page header:** the main score and the critics' score (RT tomato, fresh or rotten), large.
  An anime with no critics' score shows MAL alone.
- **Details page "Ratings" section, further down:** one card per source that has a score, with its
  value and vote count: IMDb, RT critics, RT audience, Metacritic, Letterboxd, TMDB, Trakt, Roger Ebert,
  MAL. Sources without a score are left out.
- Mockups: `.superpowers/brainstorm/1085-1797371136/content/poster-score.html` (option C) and
  `details-ratings-v2.html`.

## Non-goals

- AniList scores (MDBList has none; the app could ask AniList's public API later if users miss it).
- Sorting by IMDb or MAL: Jellyfin sorts only on its own fields. Existing sorts stay.
- Episodes, seasons, and Seerr pages for titles not in the library. Seerr could follow later, its
  titles have TMDB ids.
- Per-user MDBList keys. One key, on the server, set by the admin.

## Anti-goals

- A server without Moonbase, or without an MDBList key, must look exactly like today (Jellyfin's star and
  tomato), with no errors, spinners or empty pills.
- Scrolling a home row must not fire a request per poster on every rebuild.

## Approaches considered

| | Approach | Trade-off |
|---|---|---|
| A | Build the server side in JellyBot | One server we own, generated client; most server work |
| **B** | **Install Moonbase on Jellyfin, call `/Moonfin/...`** | **No server work, logic already written; depends on Moonfin's release cadence** |
| C | Fork Moonbase into our own plugin | Full control; we maintain code we didn't write, rebuilt per Jellyfin major |

**Picked: B**, by the user, for the five Moonbase features. A separate plugin of our own will hold
settings sync and the future friend system. If Moonbase ever gets in the way, a fork can keep the same
endpoint paths, so the app would not change.

## How it works

### Server side (Moonbase, no code of ours)

- Endpoint: `GET /Moonfin/MdbList/Ratings?type=movie|show&tmdbId=<id>`, Jellyfin auth.
- Response: `{ success, error?, ratings: [{ source, value, score, votes, url }] }`.
  `source` is one of `imdb, tmdb, trakt, letterboxd, tomatoes, popcorn, metacritic, metacriticuser,
  rogerebert, myanimelist` (`tomatoes` = RT critics, `popcorn` = RT audience). `score` is 0-100.
- `success: false` with an error when no key is set, MDBList is rate-limited, or the title is unknown.
- Moonbase's scheduled task "Moonfin MDBList Ratings Sync" pre-fills its cache for the whole library, so
  poster requests hit the cache, not MDBList (free tier: 1,000 calls a day).

### Setup the admin does once

1. Install Moonbase, set the server-wide MDBList key, keep "Moonbase Sync" on (the README says ratings
   need it).
2. Make every user get all sources (see the caveat below).

**Caveat found while reading Moonbase:** the endpoint returns only the sources in the user's Moonbase
settings. A user who never saved Moonbase settings (every Cine Maktep user) resolves to nothing and gets
the default four: `imdb, tmdb, tomatoes, metacritic`. **No MAL.** Admin defaults are skipped for such a
user (`MoonfinSettingsService.ResolveProfile` is only reached when the user has settings).

**Fix (decided): a JellyBot job writes the source list for every user.**

- New Quartz job in `plex-bot`, `MoonbaseRatingSourcesJob`, following the existing `IJob, IScheduledJob`
  pattern (`PlexBot/Jobs/LiveTvChannelsJob/` is a small example). Runs every hour; also triggerable like
  the other jobs (add it to `TriggerJobCommandValidator` and the Discord `JobModule` choices).
- Each run: `GET /Users` on Jellyfin with JellyBot's admin key, then for each user
  `GET /Moonfin/Settings/{userId}`; if the resolved global `mdblistRatingSources` lacks `myanimelist`,
  `POST /Moonfin/Settings/{userId}` with mergeMode `merge`:

  ```json
  { "settings": { "global": { "mdblistRatingSources":
      ["imdb","tomatoes","popcorn","metacritic","letterboxd","tmdb","trakt","rogerebert","myanimelist"] } },
    "mergeMode": "merge" }
  ```

  `merge` keeps everything else the user has, and creates the settings when there are none.
- Idempotent: a user who already has `myanimelist` is skipped, so a choice made in a Moonfin app is
  never undone. New users are covered on the next run, however they were created.
- Moonbase missing (404) or Settings Sync off (503): log once per run at warning level, do nothing,
  retry next run. Never fails the scheduler.
- Cine Maktep writes nothing to Moonbase; it only reads ratings.
- **Verified on the test server (Moonbase 3.1.1):** the job is required for ratings at all, not only for
  MAL. `GetRatings` takes the MDBList key from the user's resolved profile, and a user with no stored
  Moonbase settings resolves to null, so the server-wide key is never reached ("No MDBList API key
  configured"). After the job writes the user, ratings come back. Sources without a score come back as
  an entry with only `source`; the app skips them. TMDB comes back as a 0-100 number.

### App side

- **Client:** generated from Jellyfin's OpenAPI if Moonbase's endpoints appear there (step 0), otherwise
  a small hand-written Chopper service in the same style as the generated ones. Lives next to the other
  API plumbing, reached through `api_provider.dart` so auth headers are shared.
- **Provider:** a keepAlive Riverpod family keyed by `(type, tmdbId)` holding the ratings, so a poster
  that scrolls away and back is not fetched again. A failed or `success: false` answer is remembered as
  "none" for the session.
- **Main score rule (revised after the smoke test):** `myanimelist` when the ratings contain a MAL score,
  otherwise `imdb`. TMDB metadata tags anime as `Animation` (not `Anime`) with no AniList id, so a
  genre test missed them; MDBList only has MAL scores for anime. No TMDB id → no fetch, today's display.
- **Header layout (revised by the user):** the score badges sit on the same line as the rating, year and
  runtime chips, at the same size and style, instead of a separate large row.
- **Posters:** extend `ItemBaseModel.subTitle` (`lib/models/item_base_model.dart:85`) so the default line
  is `year · main score`, and the two rating sorts put the main score first.
- **Details header:** extend `Ratings` (`lib/screens/shared/media/components/small_detail_widgets.dart:8`)
  for movies and series: main score + critics' tomato, large. Falls back to today's star when there is
  no Moonbase data.
- **Ratings section:** new section on the movie and series details screens, below the overview. Cards
  open `url` on phone, desktop and web; on TV they are not focusable.
- **Logos:** IMDb, MAL, Metacritic, Letterboxd, TMDB, Trakt, Roger Ebert and RT audience icons as SVG
  in `assets/ratings/`, next to the existing tomatoes. Moonbase's `assets/*.svg` (GPL-3, like Fladder)
  can be reused.
- Strings in `app_en.arb` and `app_fr.arb` ("Ratings" / "Notes", vote counts).

## Step 0 (before any app code)

Install Moonbase on the 10.x test Jellyfin (Docker `jellyfin-jellybot`, port 8096), not production, and
check:

1. Do `/Moonfin/...` endpoints appear in `/api-docs/openapi.json`? (Generated vs hand-written client.)
2. Does `POST /Moonfin/Settings/{userId}` accept JellyBot's admin API key (the `RequiresElevation`
   policy), and does a never-configured user then get MAL from the ratings endpoint?
3. A real response for a movie, a series and an anime, to confirm the source names above.

## Left to the builder

- Exact layout, sizes and spacing, within the mockups.
- How the client is wired (generated or hand-written), per step 0.
- Tests: pure-logic tests for the main-score rule and the subtitle line, in the project's existing style
  (no new test dependencies). In `plex-bot`, a unit test for the job's "needs writing?" decision
  (missing list, list without MAL, list with MAL).
- The JellyBot change stays local to `plex-bot` and is never pushed by us.

## Wider plan (for context)

0. Moonbase on the test server → 1. **ratings (this doc)** → 2. personal rating sort → 3. server messages
and broadcasts → 4. anime badges → 5. rows from outside lists → 6. PIN on the server → 7. our own plugin:
settings sync, then friends. Each gets its own short design.
