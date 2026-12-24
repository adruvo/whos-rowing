# Steam integration

The template talks to the real Steam API through the GodotSteam GDExtension. This page says
what is in the repository, what was checked against a running Steam client, what could not
be checked, and how to bring the change into a game that was forked before it.

## What is used

| Piece | Version | Where |
| --- | --- | --- |
| GodotSteam GDExtension | 4.24 (Steamworks SDK 1.65, Godot 4.4 or newer) | `addons/godotsteam/` |
| Steam singleton | class `Steam` | used only by `src/platform/steam_backend.gd` and `steam_lobby.gd` |
| Network peer | class `SteamMultiplayerPeer`, part of the same extension binary (seen in its class list); no second addon | made by `SteamLobby` |

Game code never sees any of it. It asks `Platform.backend` (`PlatformBackend`) and
`Platform.backend.lobby()` (`PlatformLobby`).

## Binaries are fetched, not committed

`addons/godotsteam/` in git holds only `godotsteam.gdextension` (trimmed to Windows x86_64
and Linux x86_64) and GodotSteam's MIT `license.md`. The libraries are ignored by git and
downloaded by a script:

```
tools\fetch_godotsteam.cmd        Windows (also called by export.cmd and steam_check.cmd)
sh tools/fetch_godotsteam.sh      Linux, used by CI
```

Both download the release archive `godotsteam-4.24-gdextension-plugin-4.4.zip` from
https://codeberg.org/godotsteam/godotsteam/releases, compare its SHA-256 with the pinned
value and copy `win64/` and `linux64/` into `addons/godotsteam/`.

Why: GodotSteam itself is MIT and may be committed. But `steam_api64.dll` and
`libsteam_api.so` are Valve's. The Steamworks SDK Access Agreement (section 1.1 b) allows a
licensee to "reproduce and distribute" the SDK redistributables "along with the Licensee
Software in object code form". A public source template is not a game build, so that
permission does not clearly cover it. GodotSteam does the same: its source repository holds
no Steam libraries, they ship only inside the release archives. Shipping the two files
inside an exported game is exactly what the agreement allows, and the export does that.

To update GodotSteam: change the version and checksum in both fetch scripts, run
`tools\fetch_godotsteam.cmd --force`, run `tools\steam_check.cmd`, and check the method
list at the end of this page against the new release.

A clone without the binaries still runs: Godot prints three "GDExtension dynamic library
not found" errors at start and the game uses `NullBackend`.

## How the backend is chosen

`PlatformFactory.create()` returns `SteamBackend` only when all of this holds, else
`NullBackend`:

1. the extension is loaded (class and singleton `Steam` exist);
2. the game was not started with `--no-steam` (before or after `--`) and the environment
   variable `NO_STEAM` is not `1`;
3. `Steam.steamInitEx(app_id, false)` answers status 0. With Steam not running the status
   is 2 and the log says `Steam not used: ...`.

The app id is `GameConfig.STEAM_APP_ID`. GodotSteam puts it into the process environment
itself, so no `steam_appid.txt` is needed for development runs (the file stays in
`.gitignore`; never ship one). When Steam starts the game, Steam has already set
`SteamAppId`; the backend then passes 0 so the id Steam chose is kept. That is what makes
the demo, which is a separate Steam app, work from the same code.

All `tools\*.cmd` scripts set `NO_STEAM=1` (in `tools\_godot.cmd`), so tests, screenshots
and benchmarks never touch a real Steam account. Only `tools\steam_check.cmd` turns Steam on.
A normal editor or exported run with Steam open does use Steam: with app id 480 friends see
"Spacewar" while the game runs.

Mobile: the `.gdextension` file lists no Android, iOS or macOS library. An Android preset
must also put `addons/godotsteam/*` into its `exclude_filter`; a Windows export with that
filter was tested and starts clean on `NullBackend`.

## What was verified against the real Steam client

`tools\steam_check.cmd` runs the game's own `Platform` autoload headless against the running
client with app 480 (Spacewar). Result on 2026-12-12, GodotSteam 4.24, Godot 4.7.2,
Windows: 19 passed, 0 failed, 3 not checkable.

| Step | Calls proven |
| --- | --- |
| init | `steamInitEx(480, false)` status 0, no `steam_appid.txt` |
| identity | `getSteamID`, `getPersonaName` give values (never printed) |
| stats | `getStatInt` / `setStatInt` on `NumGames`, `getStatFloat` / `setStatFloat` on `FeetTraveled`, `storeStats`. The first run raised both and a new process read the stored values back, so write, store and reload work without any `requestCurrentStats` |
| achievement | `setAchievement`, `getAchievement`, `clearAchievement` on `ACH_WIN_ONE_GAME` (cleared again, not stored) |
| DLC | `isDLCInstalled` answers false for an id the account does not own |
| rich presence | `setRichPresence` true, `clearRichPresence` |
| leaderboards | `findLeaderboard("Feet Traveled")` with `leaderboard_find_result`, `downloadLeaderboardEntries` global (5 rows, rank and ids filled) and around the user (success, 0 rows: the account has no score) with `leaderboard_scores_downloaded` |
| inventory | `loadItemDefinitions` true, `getAllItems` with `inventory_result_ready`, `getResultItems`, `destroyResult`, `requestPrices` with `inventory_request_prices_result` |
| lobby | `createLobby` private for 2 with `lobby_created`, `getLobbyOwner`, `getNumLobbyMembers`, `getLobbyMemberByIndex`, `setLobbyData` / `getLobbyData`, `leaveLobby` |
| network | `SteamMultiplayerPeer.host_with_lobby` gives a connected host peer that Godot's `MultiplayerAPI` accepts as server |
| shutdown | `storeStats`, `steamShutdown` |

Also run by hand: the Windows export and the demo export start with Steam
(`Platform: steam`), with `--no-steam` and with `NO_STEAM=1` (`Platform: null`), and with
`SteamAppId` preset as Steam does.

Since 0.2.0 the backend refuses every write while the app id is 480 or the process runs as
480 (`SteamBackend.may_write`), and the check proves that instead: stats, achievement and
score come back unchanged. The rows about writing above are from the run of 2026-12-12.

Side effect of the first check run, to be honest about it: the Spacewar stats are increment
only, so `NumGames` went from 0 to 1 and `FeetTraveled` from 0 to 1.5 on the account that
ran it and Steam refused to set them back. Nothing writes there any more.

## What could not be verified on app 480

| Not verified | Why | How to verify later |
| --- | --- | --- |
| `uploadLeaderboardScore` and `leaderboard_score_uploaded` | The account has no Spacewar score, and creating a public entry under the owner's name is not harmless. The check uploads only when an entry exists | Own app, or run once the account has a score |
| `startPurchase`, `inventory_start_purchase_result`, item arriving after checkout, `getItemsWithPrices` rows, `getItemDefinitionProperty` values, `inventory_definition_update` | App 480 has no item definitions or prices for the account, and a purchase needs the owner's own app with Inventory Service set up | Own app, real purchase on a developer account |
| `activateGameOverlayToStore`, `activateGameOverlayInviteDialog` | The overlay exists only when Steam starts the game. `isOverlayEnabled` is false in development runs; the store page then opens in the browser and the invite dialog reports false | Start the build from the Steam library |
| `joinLobby`, `lobby_joined` for a guest, `join_requested`, `SteamMultiplayerPeer.connect_to_lobby`, data actually flowing between two players | Needs a second Steam account on a second machine | Two accounts, both with the build |
| `+connect_lobby` launch argument | Sent by Steam when a game is started from an invite | Same two account test |
| DLC owned = true, demo app id from Steam | Needs own app ids | Own app |

Everything in this table is implemented from the GodotSteam 4.24 source and class
reflection (argument order, types, signal signatures) and covered by unit tests against
`FakeSteam`, which mirrors those signatures. It is not proven against Steam.

## Corrections made to the earlier adapter

The first adapter was written from memory. Checked against the real extension:

- `inventory_start_purchase_result` sends the text `"success"` or `"failure"`, not a number.
- `getItemDefinitionProperty` returns `{"property", "success"}`, not a string.
- `leaderboard_score_uploaded` sends a bool.
- One `getAllItems` gives `inventory_full_update` and `inventory_result_ready` for the same
  handle. The old code read and destroyed the handle twice, which emptied the inventory.
  Now only `inventory_result_ready` is read, and a result that is not from our own
  `getAllItems` (a finished purchase) triggers a full refresh.
- Leaderboard `details` come back only when the property `leaderboard_details_max` is set.
- There is no `requestCurrentStats` since SDK 1.61; stats are ready after init.
- `steamShutdown` is called on exit, also for `get_tree().quit()`.
- `FakeSteam` answers in `run_callbacks()` like Steam, not inside the request call.

## Co-op over Steam

```gdscript
var lobby: PlatformLobby = Platform.backend.lobby()
if not lobby.is_available(): ...            # hide the co-op entry

# Host
lobby.created.connect(_on_created)
lobby.create(2, PlatformLobby.Visibility.PRIVATE)
func _on_created(success: bool) -> void:
    multiplayer.multiplayer_peer = lobby.create_host_peer()
    lobby.show_invite_dialog()               # false without the overlay

# Guest
lobby.invite_accepted.connect(lobby.join)    # invite accepted while the game runs
var from_launch: String = lobby.launch_lobby_id()   # game started from an invite
lobby.joined.connect(_on_joined)
func _on_joined(success: bool) -> void:
    multiplayer.multiplayer_peer = lobby.create_client_peer()
```

After that it is plain Godot high-level multiplayer (`@rpc`, `MultiplayerSpawner`,
`MultiplayerSynchronizer`); the host is peer 1. Close the peer and call `lobby.leave()`
when the session ends.

Without Steam `NullBackend` gives a `LocalLobby`: the first game instance calls `create()`,
the second `join(LocalLobby.LOBBY_ID)`, and the peers are ENet on localhost (port
`LocalLobby.port`). Co-op can be built and tested with two windows on one machine.

## Files a game needs

Everything below is new or changed by this integration.

```
addons/godotsteam/godotsteam.gdextension      new
addons/godotsteam/license.md                  new
.gitignore                                    two new lines for addons/godotsteam/win64 and linux64
.github/workflows/ci.yml                      fetch step, NO_STEAM, fallback run
src/platform/platform_backend.gd              store page, rich presence, lobby()
src/platform/platform_factory.gd              --no-steam / NO_STEAM
src/platform/null_backend.gd                  same additions, LocalLobby
src/platform/steam_backend.gd                 rewritten against the real API
src/platform/platform_lobby.gd                new
src/platform/local_lobby.gd                   new
src/platform/steam_lobby.gd                   new
src/autoload/platform.gd                      shutdown in _exit_tree
test/fixtures/fake_steam.gd                   rewritten
test/fixtures/fake_steam_peer.gd              new
test/unit/steam_backend_test.gd               rewritten
test/unit/steam_lobby_test.gd                 new
test/unit/platform_lobby_test.gd              new
test/unit/platform_factory_test.gd            changed
test/unit/null_backend_test.gd                one test added
test/unit/store_test.gd                       FakeSteam test pumps callbacks
tools/_godot.cmd                              NO_STEAM default for tools
tools/export.cmd                              fetch before export
tools/fetch_godotsteam.cmd                    new
tools/fetch_godotsteam.sh                     new
tools/steam_check.cmd                         new
tools/steam_check.gd                          new
docs/steam-integration.md                     new
docs/release.md, docs/architecture.md, docs/testing.md, CLAUDE.md, README.md   text
```

## Merging this into a game forked before this change

The games forked from the template commit `0619342`. From the game's folder, with the
template cloned next to it as `..\godot-game-template`:

1. Copy these files over the game's copies. None of them holds game specific code unless
   the game edited them (check `git status` first; if it did, merge by hand):

   ```
   addons\godotsteam\godotsteam.gdextension
   addons\godotsteam\license.md
   src\platform\platform_backend.gd
   src\platform\platform_factory.gd
   src\platform\null_backend.gd
   src\platform\steam_backend.gd
   src\platform\platform_lobby.gd
   src\platform\local_lobby.gd
   src\platform\steam_lobby.gd
   src\autoload\platform.gd
   test\fixtures\fake_steam.gd
   test\fixtures\fake_steam_peer.gd
   test\unit\steam_backend_test.gd
   test\unit\steam_lobby_test.gd
   test\unit\platform_lobby_test.gd
   test\unit\platform_factory_test.gd
   test\unit\null_backend_test.gd
   test\unit\store_test.gd
   tools\_godot.cmd
   tools\fetch_godotsteam.cmd
   tools\fetch_godotsteam.sh
   tools\steam_check.cmd
   tools\steam_check.gd
   docs\steam-integration.md
   ```

   Do not copy any `.uid` file. The game keeps its own for files it already has, and
   Godot creates the ones for new files on the next import; commit those.
2. Merge by hand, because the game renamed things in them: `.gitignore` (add the two
   `addons/godotsteam/` lines), `tools\export.cmd` (the fetch line after `_godot.cmd`),
   `.github\workflows\ci.yml` (the `NO_STEAM` env, the two fetch steps, the
   `steam_api64.dll` test, the fallback run step, with the game's own file names).
3. `tools\fetch_godotsteam.cmd`
4. `tools\lint.cmd`, `tools\run_tests.cmd --headless`, `tools\coverage_report.cmd`.
5. `tools\steam_check.cmd` with Steam running. As long as `GameConfig.STEAM_APP_ID` is 480
   it must end with 0 failed. With an own app id, change the stat, achievement and
   leaderboard names at the top of `tools\steam_check.gd` to the game's.

Game code that already used `Platform.backend` keeps working: nothing was removed from
`PlatformBackend`. One behaviour changed for code that used `SteamBackend` with `FakeSteam`
in its own tests: answers now arrive on `tick()`, not inside the call.

## GodotSteam calls the adapter makes

For checking against a new GodotSteam release (`Steam` class unless noted):

`steamInitEx(app_id, embed_callbacks) -> {status, verbal}`, `steamShutdown`,
`run_callbacks`, `getSteamID`, `getPersonaName`, `getFriendPersonaName(steam_id)`,
`setAchievement(name)`, `getAchievement(name) -> {ret, achieved}`, `clearAchievement(name)`,
`setStatInt`, `getStatInt`, `setStatFloat`, `getStatFloat`, `storeStats`,
`isDLCInstalled(dlc_id)`, `findLeaderboard(name)`,
`uploadLeaderboardScore(score, keep_best, details, handle)`,
`downloadLeaderboardEntries(start, end, type, handle)`, property `leaderboard_details_max`,
`loadItemDefinitions`, `getAllItems -> handle`, `getResultItems(handle)`,
`destroyResult(handle)`, `requestPrices`, `getItemsWithPrices -> [{item, price, base_price}]`,
`getItemDefinitionProperty(def, name) -> {property, success}`,
`startPurchase(items: PackedInt64Array, quantity: PackedInt32Array)`, `isOverlayEnabled`,
`activateGameOverlayToStore(app_id, flag)`, `activateGameOverlayInviteDialog(lobby_id)`,
`setRichPresence(key, value)`, `clearRichPresence`, `createLobby(type, max_members)`,
`joinLobby(id)`, `leaveLobby(id)`, `getLobbyOwner(id)`, `getNumLobbyMembers(id)`,
`getLobbyMemberByIndex(id, index)`, `setLobbyData(id, key, value)`, `getLobbyData(id, key)`;
`SteamMultiplayerPeer.host_with_lobby(lobby_id)`, `connect_to_lobby(lobby_id)`.

Signals: `leaderboard_find_result(handle, found)`,
`leaderboard_score_uploaded(success: bool, handle, score: Dictionary)`,
`leaderboard_scores_downloaded(message, handle, entries: Array)`,
`inventory_result_ready(result, handle)`,
`inventory_start_purchase_result(result: String, order_id, transaction_id)`,
`inventory_request_prices_result(result, currency)`, `lobby_created(result, lobby_id)`,
`lobby_joined(lobby_id, permissions, locked, response)`,
`lobby_chat_update(lobby_id, changed_id, making_change_id, chat_state)`,
`lobby_kicked(lobby_id, admin_id, due_to_disconnect)`, `join_requested(lobby_id, steam_id)`.

## Who's Rowing? on top of this

`LobbyScreen` (Play with friends) asks `Platform.backend.lobby()`. With Steam it creates a
lobby for four friends (`k_ELobbyTypeFriendsOnly`) and hosts the `NetSession` on the lobby's `SteamMultiplayerPeer`
through `LobbyTransport`; without Steam the same screen hosts and joins by address over
ENet. An accepted invite or a `+connect_lobby` launch opens the screen and joins.

The host can change who may come in at any time (`CrewDoor`): friends, invite only
(`k_ELobbyTypePrivate`) or closed (`setLobbyJoinable(false)`). Steam has no call that reads
a lobby type back, so the lobby also carries it as data (`access`) together with `protocol` and
`version`. The check reads that data and the answer of `setLobbyType`; it cannot see the type
itself.

**When the captain is gone** the lobby stays, and Steam gives it a new owner. That owner is the new captain (`LobbyWatch`), hosts a new
`SteamMultiplayerPeer` in the same lobby and everybody else connects to the owner; nobody has to be invited again. A captain who leaves
through the menu names the first guest with `setLobbyOwner` before it goes (`SteamLobby.give_to`). Tested with a lobby that is made up
(`test/fixtures/fake_steam_room.gd`): one account cannot change the owner of a real one, so **the first evening with two accounts has to
look at this** ([steam-two-accounts.md](steam-two-accounts.md)).

Voice: GodotSteam 4.24 has `startVoiceRecording`, `getVoice`, `decompressVoice` and
`getVoiceOptimalSampleRate`. `SteamVoice` wraps them, the pieces travel in the game's own VOICE
message. The check asks only whether the calls are there and never opens the microphone.

```
tools\steam_lobby_check.cmd
```

starts the game with Steam, presses Host and requires a real lobby owned by the player
with the session on a `SteamMultiplayerPeer`, calls the invite dialog and leaves. It
prints no ids or names and writes no stats. The game writes no Steam stats, achievements
or scores at all while it runs on app 480. Not verified: a second account joining.
