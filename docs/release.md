# Release

How a game made from this template is sold, and what in that process needs the owner's
accounts. The Steam adapter has been run against the real Steam client with Valve's test
app 480 (`tools\steam_check.cmd`); `docs/steam-integration.md` lists what that proved and
what still needs an own app (purchases, score upload, overlay, a second player). Nothing
has been run against an own Steamworks app or Google Play yet.

## Model

| Platform | Model | In code |
| --- | --- | --- |
| Steam (Windows, Linux, Steam Deck) | Premium game, free demo as a separate app, optional DLC, optional item store | `Entitlements.Model.PREMIUM` |
| Google Play | Free download, one non-consumable purchase unlocks the full game | `Entitlements.Model.FREE_WITH_UNLOCK` |

Game code only asks `Platform.entitlements`:

```gdscript
if Platform.entitlements.is_full_game(): ...
if Platform.entitlements.owns_dlc("supporter_pack"): ...
if Platform.entitlements.owns("cosmetic_pack_1"): ...
```

Rules that hold for every game: no paid random rewards (no loot boxes, no gacha), every
product lists exactly what it contains, purchases can be restored.

## Builds

```
tools\export.cmd          build\windows, build\linux          full game
tools\export.cmd demo     build\windows-demo, build\linux-demo  feature tag "demo"
```

It throws away the scenes Godot converted for earlier exports (`.godot\exported`): one of them still carried an old script id, and
the first 0.14.0 build had the wrong script behind its menu while every test in the project folder was green. For the same reason
it then plays the exported data for a few seconds and fails if the menu or the river behind it does not come.

The demo is the same project exported with `custom_features="demo"`. `is_demo()` is then
true, `is_full_game()` false and no DLC is owned. Limit content in game code by asking
`is_full_game()`; do not ship content the demo must not reveal (exclude it with the
preset's exclude filter).

Export templates for 4.7.2 must be installed (Editor > Manage Export Templates, or the
official `.tpz` from the Godot GitHub release). CI installs them itself.

## Steam

### Needs the owner

- Steamworks partner account, the app fee per game, tax and bank data.
- Creating the app, the demo app and DLC apps (each gets an app id) and their depots.
- Store pages, capsule art, age rating survey, review by Valve (allow days to weeks).
- A build machine login for SteamCMD (Steam Guard code on first login).

### GodotSteam

The GodotSteam 4.24 GDExtension is set up in `addons/godotsteam/`. Its binaries are not in
git (they contain Valve's Steamworks redistributables); `tools\fetch_godotsteam.cmd`
downloads the pinned release, and `tools\export.cmd` and CI call it. See
`docs/steam-integration.md` for the license reasoning, the verified calls and the update
steps.

To make a Steam build:

1. `tools\fetch_godotsteam.cmd` (once per clone).
2. Set `GameConfig.STEAM_APP_ID`. No `steam_appid.txt` is needed: the adapter passes the id
   to `steamInitEx`, and keeps the id Steam itself set when Steam starts the game.
3. Start the game with Steam running. The log line must say `Platform: steam`.
4. `tools\steam_check.cmd` must end with 0 failed (adjust the names at the top of
   `tools\steam_check.gd` to the game's stats, achievement and leaderboard first).
5. `tools\export.cmd` puts the GodotSteam library and `steam_api64.dll` /
   `libsteam_api.so` next to the executable. They must be in the depot.

If the extension is missing, Steam is not running, or the game is started with
`--no-steam` (or `NO_STEAM=1`), the game uses `NullBackend` and still works.

A demo is its own Steam app. Started from Steam it gets its app id from Steam, so the same
code serves the full game and the demo.

### Co-op

`Platform.backend.lobby()` creates and joins Steam lobbies and returns a
`SteamMultiplayerPeer` for Godot's high-level multiplayer; Steam relays the traffic, no
server and no port forwarding. Invites use the overlay friend picker. Nothing to set up in
Steamworks for lobbies. Usage and the local two window stand-in: `docs/steam-integration.md`.

### Store page and rich presence

- `Platform.backend.open_store_page()` opens the game's store page in the overlay, or in
  the browser when there is no overlay. Use it for the demo's "get the full game" button
  with the full game's app id.
- Players: tick **Online Co-op** (and Single-player) only. The game has no local or shared
  screen co-op: every pad on one machine moves the same rower, and a second pad plugged in
  says so (`PADS_ONE_ROWER`). Never tick Shared/Split Screen, Local Co-op or Remote Play
  Together, and keep "couch" out of the store texts.
- `set_rich_presence(key, value)`: for localized texts define tokens in Steamworks > Rich
  Presence and set the key `steam_display`.

### Demo

- Create the demo as its own app in Steamworks ("Associated Packages & DLC" > add demo).
- Upload the `demo` export with `ci/steam/app_build_demo.vdf`.
- Saves: decide per game whether the demo save carries over. Same Auto-Cloud root and file
  name make it carry over.

### DLC

- Create each DLC in Steamworks; it gets an app id. Add it to `GameConfig.DLC_APP_IDS`.
- Ownership is asked with `isDLCInstalled` through `owns_dlc(id)`.
- DLC content ships in the base depot (unlock only) or in a DLC depot (extra `.pck` loaded
  with `ProjectSettings.load_resource_pack`). The template does not load packs by itself.

### Achievements and stats

- Define them in Steamworks > Stats & Achievements with the same API names as the constants
  in `GameConfig`, then publish the Steamworks changes (they are not live before that).
- Code: `Platform.backend.unlock_achievement(id)`, `set_stat_int`, `add_stat_int`,
  `set_stat_float`, then `store_stats()` at checkpoints (end of run), not every frame.
- Stats are loaded by the Steam client before the game starts; nothing has to be requested.
- A stat marked "increment only" in Steamworks refuses a lower value: `set_stat_*` then
  returns false. An int stat cannot be written as float and the other way round.

### Leaderboards (daily seed runs)

- Create each board in Steamworks > Stats & Achievements > Leaderboards with the exact name
  in `GameConfig` (`LEADERBOARD_DAILY` is `daily_seed`). Choose sort order (descending for
  scores) and display type there. Set "Writes: Trusted" to off for a client-written board.
- For one board per day create boards from the game with a dated name instead, or keep one
  board and store the day in `details`. Decide per game; boards created by clients need
  `findOrCreateLeaderboard`, which the adapter does not call yet.
- Code: `submit_score(board, score, details)`, `fetch_top(board, count)`,
  `fetch_around_player(board, before, after)`; results arrive on `score_submitted` and
  `leaderboard_received`. `details` is up to 64 ints (seed, character, time).
- The seed for a daily run: `SimRng.daily_seed(year, month, day)` with the UTC date.
- Client-written scores can be cheated. Do not attach prizes to them.
- Without Steam, `NullBackend` keeps a local board in `user://platform_local.json`.

### Item store (Steam Inventory Service)

Used as the in-game store because Steam hosts everything: item definitions, checkout in the
overlay, ownership. No own server. `ISteamMicroTxn` is not used (it needs a web server).

Owner setup in Steamworks:

1. Enable the Inventory Service for the app (Steamworks > Community > Inventory Service).
2. Write the item definitions JSON (start from `ci/steam/inventory_itemdefs.example.json`)
   and upload it there. Each item: `itemdefid` (the number in `GameConfig.STORE_ITEMS`),
   `type` `item`, `name`, `description`, `price` (for example `1;USD499`, Steam converts
   currencies) or `price_category`, `icon_url`, `tradable` / `marketable` false unless a
   market is really wanted.
3. Do not define `generator`, `bundle` with random weights or `playtimegenerator` items
   that are sold: that would be a paid random reward.
4. Publish, then test with a real purchase on a developer account.

Code path: `Platform.iap` is a `PlatformInventoryIap` on Steam. `request_products()` gives
names and localized prices, `purchase(id)` opens the Steam overlay checkout, the item
arrives through an inventory result and `purchase_finished(id, true)` fires. If the player
closes the checkout, Steam sends nothing; the purchase stays pending and resolves on a
later inventory update. The store UI must not block on it.

Limits to know: the Inventory Service is trust based on the client side. For cosmetics that
is fine. Do not sell anything competitive through it.

### Cloud saves

Steam Auto-Cloud, no code: Steamworks > Cloud > enable, set quota, add a root for
Windows (`WinAppDataRoaming`, sub directory = `custom_user_dir_name`, pattern `save.json`)
and Linux (`LinuxXdgDataHome`, sub directory `godot/app_userdata/<name>` unless a custom
user dir is set; check the real path with a Linux build first). Sync `save.json` only, not
settings (they are per machine) and not `.bak` files.

### SteamPipe upload

```
tools\export.cmd
tools\export.cmd demo
steamcmd +login <build_account> +run_app_build <full path>\ci\steam\app_build.vdf +quit
steamcmd +login <build_account> +run_app_build <full path>\ci\steam\app_build_demo.vdf +quit
```

Replace the placeholder ids in `ci/steam/*.vdf` first. `SetLive` is empty on purpose: the
build is uploaded, then set live on a beta branch by hand, tested from the Steam client,
and only then moved to `default`. Automating the upload in CI needs the build account's
credentials as repository secrets (`config.vdf` / TOTP); not set up in this template.

### Steam Deck

Test at 1280x800 with a gamepad only: `tools\deck.cmd 1280x800 evening` walks every screen
with simulated pad presses and fails on lost focus, unreachable controls, text off its panel
or under 16 px, and keyboard words; `tools\deck.cmd 1280x800 fresh` is the first launch. A
real Deck is still needed for the input itself. The Linux export is what Deck runs natively. Deck Verified needs: all
text readable, gamepad glyphs shown, no launcher, on-screen keyboard for text entry.

## Google Play (free download, one unlock)

### Needs the owner

- Google Play Console developer account, identity verification, a payments profile.
- Upload key and Play App Signing, store listing, content rating, data safety form.
- For new personal accounts: the closed test with testers before production access.

### What is in the template and what is not

In: `Entitlements.Model.FREE_WITH_UNLOCK` is chosen on mobile (`OS.has_feature("mobile")`),
`is_full_game()` asks the `IapBackend` for `GameConfig.FULL_UNLOCK_PRODUCT`,
`purchase_full_game()` starts the purchase, `restore_purchases()` exists in the interface.

Not in: an Android export preset and a Play Billing adapter. To add them:

1. Install the Android build template and add an Android preset (package name, signing).
2. Add the official Godot Google Play Billing plugin for Godot 4.
3. Write `src/store/play_billing_iap.gd` extending `IapBackend`: query the product, start
   the billing flow, acknowledge the purchase (unacknowledged purchases are refunded after
   3 days), query owned purchases on start for restore.
4. Return it from `Platform._create_iap()` when the plugin singleton exists.
5. Create the product in Play Console as a one-time, non-consumable product with the id
   in `GameConfig.FULL_UNLOCK_PRODUCT`. Test with license testers.

Until that adapter exists, mobile builds use `NullIap`, where purchases succeed only in
debug builds.

## Before every release

- `tools\lint.cmd`, `tools\run_tests.cmd --headless`, `tools\coverage_report.cmd` green.
- `tools\screenshots.cmd` reviewed at all three sizes.
- Save from the previous public version loads (add it as a fixture).
- Version bumped in `project.godot`.
- Exported build started once by hand on each platform.
