# Testing

Four layers, from fast to slow. All of them are run by CI except the Windows screenshots.

| Layer | Command | What it proves |
| --- | --- | --- |
| Lint and type check | `tools\lint.cmd` | Format, style, every script compiles with unsafe code as errors |
| Unit and integration tests | `tools\run_tests.cmd --headless` | Rules, save, settings, platform, store, UI navigation |
| Coverage report | `tools\coverage_report.cmd` | Every non-view class is named in a test |
| Visual playtest | `tools\autoplay.cmd` | The real game plays a whole voyage from the menu; screenshots |
| Network test | `tools\net_test.cmd` | Host and guest processes on localhost play a voyage and must agree |

## Lint and type check

```
pip install "gdtoolkit==4.5.0"
tools\lint.cmd            check
tools\lint.cmd --fix      run gdformat in place first
```

Three steps: `gdformat --check src test tools`, `gdlint src test tools` (rules in
`.gdlintrc`, line length 100), then `tools/check_scripts.gd` loads every script in `src/`,
`test/` and `tools/` and fails if one does not compile.

The type check is strict because `project.godot` turns these GDScript warnings into errors
(addons are excluded through `directory_rules`): `untyped_declaration`,
`unsafe_property_access`, `unsafe_method_access`, `unsafe_cast`, `unsafe_call_argument`.
In practice: declare every type, and narrow a `Variant` before using it:

```gdscript
var raw: Variant = data.get("score", 0)
if raw is int:
	var score: int = raw
```

gdtoolkit 4.5.0 parses all syntax used in the project on Godot 4.7.2, including typed
dictionaries. If a newer syntax ever breaks `gdformat`, do not use that syntax.

## Tests (gdUnit4 6.2.3)

```
tools\run_tests.cmd --headless                              all tests, no window (CI mode)
tools\run_tests.cmd                                         all tests in a real window
tools\run_tests.cmd --headless res://test/unit              one folder
tools\run_tests.cmd --headless res://test/unit/sim_rng_test.gd
```

Exit code 0 means all passed, 100 means failures. HTML and XML reports go to `reports/`.

What the script runs, verified on Windows with Godot 4.7.2:

```
godot --headless --path . --import
godot --headless --path . -s -d --remote-debug tcp://127.0.0.1:0 ^
    res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://test -c --ignoreHeadlessMode
```

Facts found while setting this up:

- The stock `addons\gdUnit4\runtest.cmd -a res://test -c` (with `GODOT_BIN` set) works and
  opens a window. It cannot run headless because it passes its arguments to the test tool,
  not to the engine.
- Headless without `--ignoreHeadlessMode` aborts with exit code 103 ("Headless mode is not
  supported"). With the flag, all tests here pass headless, including the scene runner
  tests: they send key and gamepad events through `Input.parse_input_event`, which works
  without a display. Tests that need real mouse positions or rendering would not; put such
  checks in the autoplay run instead.
- `--remote-debug tcp://127.0.0.1:0` only stops Godot from opening its interactive
  debugger on a script error. The two "remote port" error lines it prints are expected.
- The import step must run first so new `class_name` scripts and the translations exist.
- A failing test that leaves the tree paused can keep a windowed run from exiting. The
  suites unpause in `after_test`; keep that when adding pause related tests.

### Layout

```
test/unit/           one suite per class or small group of classes
test/integration/    scene runner suites: menu navigation, game flow
test/fixtures/       saves/v1.json ... one file per save version, broken files, FakeSteam
```

### Rules for tests

- Tests are statically typed like the rest of the code.
- Never touch the real user files: suites that use `Settings` or `Save` call
  `Settings.use_path(...)` / `Save.use_path(...)` with a path from `create_temp_dir`.
- Scene runner suites set `Settings.set_reduced_motion(true)` so tweens do not add timing.
- A scene under test must not change scenes (`SceneRouter.go_to` would replace the test
  runner). Scene changes are covered by the autoplay run.
- Game scenes pause when the window loses focus. Suites that load them set
  `DevTools.force_automated = true`.
- Save format: every version has a fixture and a test that loads it
  (`test_every_version_has_a_fixture` fails when one is missing).
- Platform code is tested against `NullBackend` and, for the Steam adapter, against
  `test/fixtures/fake_steam.gd`, which mirrors the GodotSteam method and signal names.
  Test runs set `NO_STEAM=1` and never use a real Steam account. The real client is
  checked by hand with `tools\steam_check.cmd` (see `docs/steam-integration.md`).

## Coverage report

GDScript has no working line coverage tool, so the template uses a simple rule:

```
tools\coverage_report.cmd
```

lists every script in `src/` and whether any test file names its class (or autoload). The
command fails when a class outside the view folders (`src/game`, `src/ui/main_menu`,
`lobby`, `settings`, `pause`, `dialogs`, `widgets`) is not named. It must stay at 100 percent. It is
a floor, not a proof: it shows that a test exists, not that the test is good.

## Visual playtest

```
tools\autoplay.cmd                    1920x1080, screenshots in out\smoke
tools\autoplay.cmd 1280x800           Steam Deck size
tools\autoplay.cmd 1920x1080 peek --river=2 --leg=3     a quick look at one leg
tools\screenshots.cmd                 1920x1080, 1280x800, 2560x1080 into out\screens\<size>
```

`tools/autoplay.gd` (on `tools/playtest_base.gd`) is attached when the game starts with
`-- --autoplay=smoke`. It sends real key and gamepad events, checks the expected screen
after each step and saves a PNG after `RenderingServer.frame_post_draw`. The smoke tour:
menu, hat, settings, Slovak, crew screen (hosting), a whole solo voyage (one crate carried
by hand with keys, the rest by the `AutoPilot`), pause, result, boatyard purchases, leave
and Continue from the save, the win screen, then a forced loss and the quit dialog.
`--speed=N` runs the game faster between screenshots, `--demo` plays the demo cut.
It needs a real window (not `--headless`) and uses its own settings and save files. Exit
code 0 and the line `AUTOPLAY OK` mean every step saw what it expected.

The screenshots are for looking at. After any visible change open them and check: nothing
clipped or overlapping at 1280x800, focus ring visible, text readable, hints match the
device. `out/` is ignored by git and by Godot (`out/.gdignore`).

## Network test (two processes)

```
tools\net_test.cmd                 windowed, screenshots in out\host and out\client
tools\net_test.cmd --headless      as CI runs it (tools/net_test.sh on Linux)
tools\net_test.cmd "" 1            real time, for honest bandwidth numbers
```

Starts two instances of the real game (`--netplay=host`, `--netplay=client`,
`tools/netplay.gd`). The host opens an ENet lobby on localhost, the guest joins, both sit
down; the host's seat is rowed by the `AutoPilot`, the guest rows from what it sees in
snapshots. They play the demo voyage (two legs with the boatyard between). Both write
`out/<role>/track.csv`; `tools/net_compare.gd` then requires that

- snapshots with the same leg and tick hold the same boat position on both sides,
- the boat each instance had on screen at the same wall clock moment is within 1 m
  times the game speed of the run,
- both reached the end of the last leg.

It prints bytes sent and received and frame times. The same session logic is also
covered in one process by `test/unit/net_test.gd` and `test/integration/game_flow_test.gd`.

## Balance test

`test/unit/balance_test.gd` plays seeded voyages with `AutoPilot` crews of different
skill on every river and checks that good crews win, sloppy crews lose cargo, payouts stay
in the range the boatyard prices assume and the same seed gives the same result.

## Performance bench

```
tools\bench.cmd [frames] [WxH]
```

`tools/bench.gd` opens the last leg of the hardest river with every add-on bought, rows
it with the `AutoPilot`, turns vsync off and prints average, p95 and worst frame time,
`Performance` monitors and the cost of one sim tick. Measured numbers are kept in
[plan.md](plan.md).

## CI

`.github/workflows/ci.yml` on every push to `main` and every pull request (Ubuntu,
`chickensoft-games/setup-godot@v2`, Godot 4.7.2 without .NET, export templates included):

1. `gdformat --check`, `gdlint`
2. import, type check, all tests headless, two process network test, coverage report
3. export Windows and Linux (full and demo), start the Linux build headless for 120 frames
4. upload test reports and builds as artifacts

A second job runs the autoplay smoke under `xvfb` at 1280x800 and uploads the screenshots.
It uses software rendering and is marked `continue-on-error`: it informs, it does not block.
