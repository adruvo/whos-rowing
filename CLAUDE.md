# Conventions for agents working in this repository

Who's Rowing?: co-op rowing comedy. Design in `docs/gdd.md`, state and next steps in
`docs/plan.md`.

Godot 4.7.2 standard build (not .NET). GDScript only. Read `docs/architecture.md` first.

## Hard rules

- Static typing everywhere. `untyped_declaration`, `unsafe_property_access`,
  `unsafe_method_access`, `unsafe_cast` and `unsafe_call_argument` are errors in
  `project.godot`. Do not lower them; fix the code (typed locals, `is` checks before use).
- Game rules live only in `src/sim/` as `RefCounted` classes: no `Node`, no autoloads, no
  `Input`, no `Time`, no global `randi()` / `randf()`. Randomness through `SimRng`, time
  through `step()`.
- Autoloads never contain game rules. Put logic in a plain class and test it.
- No store or platform SDK calls outside `src/platform/` and `src/store/`. Game code asks
  `Platform.entitlements` / `Platform.iap` / `Platform.backend`.
- No paid random rewards. No `ISteamMicroTxn` (needs an own server).
- UI text is a translation key from `locale/strings.csv` with both `en` and `sk` filled.
- Every screen must work with keyboard, gamepad, mouse and touch: set a first focus, keep
  focus states visible, open modals with `UiOverlay.open` and close with `UiOverlay.close`.
- The picture stands still in ordinary play. `ScreenShake.nudge` and `HitStop` are for a moment
  that comes at most every 20 seconds or so (a boss falls, the run is lost), never for hits,
  pickups, shots or placing. The weight of a hit belongs to the thing that is hit.
- Never use the em dash or en dash characters anywhere. Plain hyphen only.
- Commits: short imperative subject, no AI attribution, no Co-Authored-By lines.
- Never chain tests and `git push` in one command. Run, read the result, then push.
- Documents go in `docs/`. Update them in the same change as the code.
- No secrets, keys, personal e-mail addresses or local user paths in the repository.
  Only assets whose license allows redistribution, with the license file next to them.

## Commands (Windows, from the repository root)

```
tools\lint.cmd                       gdformat --check, gdlint, compile all scripts
tools\lint.cmd --fix                 reformat first
tools\run_tests.cmd --headless       all tests, exit 0 = green (this is what CI runs)
tools\run_tests.cmd --headless res://test/unit/save_store_test.gd
tools\coverage_report.cmd            every non-view class must be named in a test
tools\autoplay.cmd [WxH] [scenario]  scripted playtest (smoke, peek, falls, fog, rivers, wardrobe), PNGs in out\<scenario>
tools\tour.cmd [WxH]                 menus of 0.3.0, both hulls, a daily river, PNGs in out\progress
tools\first_minutes.cmd [WxH] [lang] [minutes]  a new player who rows badly, out\first
godot --path . -- --voyage=N [--speed=3] [--album=8]   a whole voyage of river N alone, to the end panel
godot --path . --fixed-fps 30 -- --film=N --leg=3      is the picture calm? pictures and camera.csv
godot --path . --fixed-fps 30 -- --film=N --leg=3 --calm --fall=0   only that waterfall (or --wonder, --bridge)
godot --headless --path . -s res://tools/pace_probe.gd   dock, pinned and quiet seconds
godot --headless --path . -s res://tools/dock_probe.gd   dock only, by crew and how many hoist (tide_probe.gd: the steps of high water)
tools\deck.cmd [WxH] [evening|menus|fresh] [--lang=sk]  pad only: focus, reach, text size, prompts
tools\net_test.cmd [--headless] [speed] [guests] [rtt ms] [jitter ms] [loss %]   real processes
tools\net_trouble.cmd [rtt ms] [jitter ms] [loss %]   crash, way back, late join, cut line, kick, frozen machines, captain gone
tools\net_trouble.cmd 120 20 2 "" 0 handover river,dock,yard,join,leave,close 2,3,4   every way to lose a captain, 18 crews
tools\screenshots.cmd                the same at 1920x1080, 1280x800 and 2560x1080
tools\look.cmd [WxH] [0,1,5|seq|panels|wonders]  same moments on each river for before and after
tools\bench.cmd [frames] [WxH] [--river=N] [--quality=0] [--census]  frame time of the busiest leg, triangles by kind, sim cost
tools\build_icon.cmd                 app icon from tools\icon_art.gd
tools\build_splash.cmd               pictures of the start, taken from the menu river
tools\music_export.cmd [theme]       WAV files, spectrograms and numbers in out\music
tools\build_theme.cmd                regenerate src\ui\theme\main_theme.tres
tools\export.cmd [demo]              release builds in build\
```

`GODOT_BIN` overrides the Godot executable. Lint needs `pip install "gdtoolkit==4.5.0"`.

## Workflow

1. Make the change with tests. New class outside the view folders: add a unit test that
   names it, or `tools\coverage_report.cmd` fails.
2. `tools\lint.cmd`, then `tools\run_tests.cmd --headless`.
3. Anything visible changed: run `tools\autoplay.cmd` and look at the PNG files yourself.
   The UI must look deliberate at 1920x1080 and at 1280x800.
4. After adding a script with `class_name`, the class cache must be refreshed
   (`godot --headless --path . --import`); the tool scripts do it for you.

## Gotchas found while building the template

- Godot's default `ui_accept` / `ui_cancel` have no gamepad button. They are overridden in
  `project.godot`; keep the override.
- `Control.set_anchors_preset` on a node that is not laid out yet gives a zero sized
  control. Use `set_anchors_and_offsets_preset`.
- Do not tween the position of a container child: the container sets it. Slide a node
  that is placed by anchors (see `Juice.slide_in`).
- A `SceneTree` script run with `-s` cannot use autoload names in `_init`. Tools that need
  autoloads work in `_process`.
- Folders `out/`, `build/` and `reports/` hold a `.gdignore` so Godot does not import
  screenshots and builds. Keep those files.
- gdUnit4 `scene_runner` scenes must not call `SceneRouter.go_to`: it would replace the
  test runner's scene. Scene changes are covered by the autoplay smoke run.
- Typed parameters reject freed objects at the call site. Hold possibly freed nodes in a
  `Variant` and check `is_instance_valid` first (see `ObjectPool.acquire`).
- Music: read `docs/music.md`. Own compositions only. `src/music/` is shared between games:
  keep game names out of it and raise `MusicCache.VERSION` when the sound of a voice changes.
- gdtoolkit 4.5.0 parses everything used here, including typed dictionaries. If a newer
  syntax breaks `gdformat`, avoid the syntax.

## Game specific rules

- Sim space: x across the river, y downstream, heading 0 = downstream. 30 ticks per
  second (`BoatSim.DT`). The view maps sim (x, y) to world (x, 0, -y) in `WorldView`.
- Only the host (or solo) owns a `VoyageSim`. Everything a guest shows comes from the
  voyage state dictionary (`Game.publish`) and `LegSnapshot`. A new thing the guest must
  see goes into one of those two and into `SnapshotCodec` with a test; `decode` must
  clamp every index it reads, the bytes come from the network.
- `Game` reads input through `set_input_source`; tests and tools drive it with
  `AutoPilot` (`game.pilots[slot]`), never by faking rules in the view.
- A changed message or snapshot needs a higher `NetWire.PROTOCOL`. A seat belongs to an
  identity (`CrewRoster`), never to a peer id: guests come and go.
- Voice: `VoiceChat.may_record` is the only door to the microphone. Never record in automated
  runs, never store a piece of voice.
- A river is saved by id, not by number. New rivers may come in between.
- Never write Steam stats, achievements or leaderboard scores while the app id is 480.
  Stats live in the save (`SaveProfile.stats`).
- Do not close a `MultiplayerPeer` inside its own `poll()` (engine crash): see
  `NetSession._pending_fail`.
- A typed constant of nested packed arrays (`const X: Array[PackedColorArray] = [[...]]`)
  comes out empty in 4.7.2. Use one flat packed array and index it.
- A guest's own oar and character are predicted with the same sim classes the host runs
  (`GuestPredictor`). Change movement in `CrewMotion` / `OarSim`, never only in `CrewSim`.
- Text on a first leg stays minimal (`GameHints`): show it in the world before you write it.
- The renderer is Forward+ with a fallback to Compatibility. Check a changed shader in both
  (`--rendering-method gl_compatibility`). A uniform must not share its name with a local of an include.
- `WaterShape.wave` and `wave()` in `look.gdshaderinc` are one formula in two places.
- Scenery that can come between camera and boat goes through `Veil.cover`; crew, hull and crates never do.
- A world shader writes `ALBEDO = calm(...)`: Compatibility burns pale colors out otherwise.
- The engine logo must never be seen: keep `config/icon`, `boot_splash/image` and `modify_resources` in
  every Windows preset (`test/unit/app_icon_test.gd`).
- `MeshKit` needs `vertex_color_is_srgb` and correct winding: without the first the
  palette looks washed out, with the wrong winding faces are lit from behind.
- `Array.sort_custom` is not stable: give equal elements a tie breaker.
- Automated runs set `NO_STEAM=1`. Tools: `--autoplay=smoke|peek|falls|wardrobe`, `--first=N`,
  `--deck=evening|menus|fresh`, `--netplay=host|guest1` with
  `--speed=N --port=N --demo --clumsy --album=N --lang=sk`; `--cheap` draws only the screenshot frames (CI).

## Mobile

- `AudioStreamWAV.loop_end` is the last frame, not the length: `total` crashes on Android.
- Never open the pause menu directly in an application notification, use `call_deferred`.

## Changing shared pieces

- Save format: bump `SaveMigrations.CURRENT_VERSION`, add one step, one fixture, one test.
  Never edit an old step.
- Theme: edit `Palette` / `ThemeBuilder`, run `tools\build_theme.cmd`, commit the `.tres`.
- New setting: field in `SettingsData` (default, read, write, reset), setter and apply in
  `Settings`, a row in `settings_screen.gd`, keys in the CSV, tests for all three.
- New platform feature: add it to `PlatformBackend` with a local `NullBackend` version and
  tests first, then to `SteamBackend` and `FakeSteam`, then document it in `docs/release.md`.
