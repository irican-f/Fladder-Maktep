# One notification bus in JellyMaktep: design

Date: 2026-12-16. Status: agreed in conversation, written up for approval.

## Intent

The admin wants to tell users things (maintenance tonight, a new feature), and every other kind of notice
(JellyBot "ready to watch", new titles in the library, later friends' activity) should travel through **one
channel**, with **one inbox** whose read state follows the user across devices. Today the app's background
worker pulls three sources separately (Jellyfin new items, JellyBot ready events, Seerr requests), each with its
own cursor, shows OS notifications, and keeps no inbox; only JellyBot has a history page.

Neither Moonbase nor JellyBot can be that shared channel without hacks (Moonbase has no "send to user X" API;
its push goes through Moonfin's relay, which only reaches Moonfin apps). So the bus lives in our plugin,
**JellyMaktep**, built by **porting Moonbase's notification centre** (GPL-3, like Fladder) rather than writing
one from scratch, and Moonbase's own messages and notifications stay switched off: one system to maintain.

## Goals

- **One feed per user** in JellyMaktep, one cursor, history and read state stored on the server.
- **Sources:**
  - Admin **server messages**: title, Markdown body, colour, optional link button, start/end dates, audience
    (everyone / users / admins), delivery **popup** or **inbox** (Moonbase's model).
  - **JellyBot "ready to watch"**: JellyBot posts each event to the plugin for the user concerned.
  - **New in the library**: detected by the plugin itself (Moonbase's `NewMediaNotifier`), per-user on/off.
  - Later: friends' activity (another event type, no new channel).
- **When something pops up:** only admin messages marked "popup", once per user; dismissing on one device
  marks it read everywhere. Nothing automatic ever pops up (same no-nagging rule as reviews).
- **OS notifications:** every type, as today, via the existing background check (Workmanager on Android, timer
  on desktop, check on app open), which now pulls **one** feed instead of JellyBot + Jellyfin new items.
- **Live while the app is open:** a new notification refreshes the inbox and shows the popup at once, via
  Jellyfin's websocket the app already keeps open.
- **Inbox in the app:** a bell in the side rail with an unread count; list newest first mixing all sources with an
  icon per type; tap opens the title or follows the message's link; "Tout marquer comme lu". JellyBot's
  current notifications page is folded into it; JellyBot's own settings ("notify me for this series", "only my
  additions") stay in JellyBot's settings.
- **Admin writes messages** in the plugin's page in the Jellyfin dashboard (ported from Moonbase's Messages tab).
  An editor inside Cine Maktep's admin panel can come later.

## Non-goals

- Push to closed apps without polling (needs our own Firebase project in Cine Maktep: a later project).
  Closed apps keep learning through the background check (about every 15 min on Android), as today.
- Seerr notifications: the app keeps reading Seerr directly, as a separate source of the worker.
- Moonbase's Seerr webhook, push relay/FCM, templates editor, kids-mode asks, calendar reminders.
- An in-app message editor (dashboard page only for now).

## Anti-goals

- No automatic popups; only admin messages explicitly marked "popup".
- A user never sees another user's notifications; per-user endpoints always use the caller.
- No growing id lists through URLs, no per-source round trips per check (see the project rule: data work
  happens in the plugin, the client makes one call that returns ready data).
- A server without JellyMaktep behaves as today (current worker sources, JellyBot notifications page).

## Constraints

- JellyMaktep targets Jellyfin 12 (production 12.1.0); test server `P:/Temp/Jellyfin12` (port 8097, `fladder`/
  `fladder` admin, `fladder2`/`fladder2`, JMTest library). Repo `Z:/Projets/jellymaktep` (public,
  `irican-f/jellymaktep`), reviews already there.
- JellyBot (`Z:/Projets/plex-bot`) is never pushed by us; commits stay local.
- Cine Maktep rules as before: generated Riverpod, `FladderSnack`, strings in `app_en.arb`/`app_fr.arb`, minimal
  upstream diffs, no new test deps, `fvm flutter`.
- Old Cine Maktep versions still poll JellyBot's notification endpoints: JellyBot keeps serving them during the
  transition.

## Approaches considered

| | Approach | Trade-off |
|---|---|---|
| A | Bus in the app: extend the worker with Moonbase messages + a local inbox | Small, but one request per source, inbox and read state per device |
| B | Use Moonbase's channel for JellyBot (fake Seerr webhook) | Works technically; fragile dependency on Moonbase internals, and no delivery gain for Cine Maktep |
| **C** | **Port Moonbase's notification centre into JellyMaktep, add a "send to user" endpoint** | **One system we own, one feed, shared read state; plugin work + a small JellyBot change** |

**Picked: C**, by the user.

## How it works

### Plugin (JellyMaktep): what to port from Moonbase

Moonbase source (read-only clone, or GitHub `Moonfin-Client/Plugin`, tag 3.1.1), `Jellyfin/backend`:

| Port | From | Notes |
|---|---|---|
| ✓ | `Services/NotificationCenter.cs` | The bus: `Send(userId, notification)` |
| ✓ | `Services/NotificationStore.cs` | Per-user history + read state (Moonbase keeps 50 per user; keep that unless it proves short) |
| ✓ partly | `Api/NotificationsController.cs` | History, read, prefs; drop push registration, test push, templates, Seerr webhook info |
| ✓ | `Api/MoonfinMessagesController.cs` + `ServerMessage` model + Messages tab of the config page | Server messages and the quick broadcast |
| ✓ | `Services/NewMediaNotifier.cs` | New titles per user, honouring the user's on/off preference |
| ✗ | `PushDeliveryService`, `FcmSender`, `RelaySender`, `SeerrWebhookService` | See non-goals |

Rename everything to the JellyMaktep namespace and routes; keep Moonbase's attribution in file headers (GPL).

### Plugin endpoints (all under `/JellyMaktep/Notifications`)

- `GET ?after=<cursor>&limit=` (caller): the feed, newest first, paged on the server, with `UnreadCount` and the
  next cursor. Includes the caller's notifications and the server messages active for them, each with its read
  state. One call per background check.
- `POST /Read` (caller): mark given notification ids read, or all.
- `GET`/`PUT /Prefs` (caller): at least `NewMedia` on/off.
- `POST /{userId}` (admin / API key, `RequiresElevation`): send one notification to a user. Body: type
  (`jellybot.ready`, later others), title, body, optional `ItemId` and link. This is what JellyBot calls.
- Admin messages: Moonbase's `GET/POST/DELETE /Admin/Messages`, order and broadcast, under `/JellyMaktep`.
- Live: when a notification is sent to a user (or a popup message becomes active), the plugin notifies that
  user's open sessions over Jellyfin's websocket so the app refreshes the feed; the builder picks the Jellyfin
  12 mechanism (for example a general command) and the app handles it.

### JellyBot

- Its "ready to watch" producer posts each event to `POST /JellyMaktep/Notifications/{jellyfinUserId}` with
  its existing Jellyfin admin API key, after its own filters ("notify me for this series", "only my additions").
- If the plugin is missing (404) it logs and keeps its own notification storage as today, so nothing is lost.
- Its own `/api/notifications` endpoints stay for older app versions; removing them is a later clean-up.

### App (Cine Maktep)

- Plugin present: the background worker replaces its Jellyfin "new items" and JellyBot sources with one call to
  the feed (cursor stored per account, as today); Seerr stays a separate source. Plugin absent: the worker is
  unchanged.
- Bell in the side rail with the unread count (only when the plugin is present); inbox page as in the Goals;
  tapping marks read; "Tout marquer comme lu".
- Popup for active "popup" messages the user has not read, shown once (on open, or live), with the link button.
- JellyBot's notifications page is replaced by the inbox when the plugin is present; JellyBot's notification
  settings stay where they are.
- The existing per-account "new items" switch maps to the plugin's `NewMedia` preference.

## Decisions from the builder check

Confirmed by the user one by one (2026-12-16): new-media notifications off by default; one notification per
title with "ready" winning; the inbox starts empty. The others are my calls.


- **One notification per title, not two.** "New in the library" and JellyBot "ready" often describe the same
  download, in no reliable order. The plugin keys notifications by title (series id for episodes): a second one
  for the same key within 24 h replaces the first instead of adding a row; "ready" wins over "new" (more
  specific). JellyBot's payload therefore carries the item id and, for episodes, the series id. The worker's
  `dropJellybotReported` filter goes away.
- **Structured feed, text rendered by the app.** Feed items carry a type plus fields (item/series ids, kind,
  season/episode numbers, counts), and the app renders them with its existing strings (`jellybotKind*`,
  `notificationNewItems`…), in the user's language, as today. Only admin messages carry free text (written by
  the admin). Moonbase's `NotificationTemplates`/`Compose` are not ported.
- **"New in the library" preference lives on the server, one per user** (Moonbase's model, default off). Migration
  never turns anything off: on first contact, if this device's existing "new items" switch is on, the app sets
  the server preference on. The per-account "notifications on this device" switch (`updateNotificationsEnabled`)
  stays a device-level OS toggle for all types. Moonbase's per-library and "only shows I watch" options are not
  ported (later if asked).
- **App branch:** build on `feat/personal-reviews` (it holds the plugin client and presence check, and touches the
  same rail/router files); merge order becomes ratings → reviews → notifications.
- **JellyBot filters at send time.** It posts one notification per user who should get it, after its filters.
  Changing a JellyBot setting later does not bring back earlier events (accepted).
- **Device opt-out is Android's own setting (user-confirmed after the Android test).** With the plugin, the
  background check runs for every account whatever the device switch; what a user receives is decided on the
  server (NewMedia, JellyBot filters), and a user who wants nothing on a device turns off Cine Maktep's
  notifications in the OS. Otherwise admin messages would never reach users who never touched the switch.
- **The inbox starts empty.** JellyBot's past "ready" history is not imported; it stays in JellyBot's database and
  its page remains for older app versions.

## Left to the builder

- Store format (follow Moonbase's), cursor encoding, the exact live mechanism over Jellyfin's websocket.
- Inbox and popup styling within the app's existing widgets; icons per type.
- How the worker migrates its stored cursors for accounts that switch to the plugin feed (no duplicate burst
  of OS notifications on the first check).
- Tests: plugin unit tests for per-user isolation, read state, message audience/start/end, and the send
  endpoint's auth; app pure-logic tests for feed merging and "popup once"; a JellyBot unit test for the post.

## Follow-up (user request, 2026-12-16)

- **Extensions menu in Cine Maktep's admin panel**: list installed plugins and open their settings inside the
  client, starting with JellyMaktep's Messages page, so the admin no longer needs Jellyfin's web dashboard.
  Then test message writing from Cine Maktep itself. Separate design, after this feature.

## Wider plan (for context)

1. ratings (done, branch) → 2. personal reviews (done, branch) → **3. notification bus (this doc)** → 4. anime
badges → 5. rows from outside lists → 7. JellyMaktep: settings sync, then friends (which posts its activity to
this bus). PIN on the server: dropped.
