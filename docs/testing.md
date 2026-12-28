# Testing

Four layers, from fast to slow. All of them are run by CI except the Windows screenshots.

| Layer | Command | What it proves |
| --- | --- | --- |
| Lint and type check | `tools\lint.cmd` | Format, style, every script compiles with unsafe code as errors |
| Unit and integration tests | `tools\run_tests.cmd --headless` | Rules, save, settings, platform, store, UI navigation |
| Coverage report | `tools\coverage_report.cmd` | Every non-view class is named in a test |
| Visual playtest | `tools\autoplay.cmd` | The real game plays a whole voyage from the menu; screenshots |
| Network test | `tools\net_test.cmd` | 2 to 4 processes play a voyage, also on a simulated bad line, and must agree |
| Crew trouble | `tools\net_trouble.cmd` | Real processes: crash and way back, late join, cut line, old version, kick, host leaves |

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
tools\autoplay.cmd 1920x1080 falls --river=1            the first waterfall, step by step
tools\autoplay.cmd 1920x1080 fog                        fog, calls, bailing, contracts
tools\autoplay.cmd 1920x1080 rivers --out=_after      dock and two moments on all six rivers
tools\autoplay.cmd 1920x1080 wardrobe --out=_after    every hat, paint and pennant up close
tools\screenshots.cmd                 1920x1080, 1280x800, 2560x1080 into out\screens\<size>
```

Before and after pictures of the look (`tools/look_tour.gd`), the same moments every time:

```
tools\look.cmd 1920x1080 "0,1,2,3,4,5" --speed=6   dock, open water, landmark, bridge, gorge, fall, pool
tools\look.cmd 1920x1080 seq                     frame by frame: a stroke, a splash, a waterfall
tools\look.cmd 1920x1080 panels                  pay slip and boatyard
tools\look.cmd 1920x1080 crew                    faces, strokes, falls, wet and cold crew from close by
tools\look.cmd 1280x720 wonders --rivers=3 --legs=1,2   what each leg is remembered for, at 50, 34, 18 and -4 m
tools\look.cmd 1280x720 deeds --rivers=3 --legs=1,2     what waits for the whole crew: ahead, close, after
```

Add `--quality=0` for the low graphics level.

Somebody who makes trouble, with four players, frame by frame (`tools/trouble_film.gd`):

```
godot --path . --fixed-fps 30 --resolution 1280x720 -- --meet=goose --out=_goose
godot --path . --fixed-fps 30 -- --meet=troll+goose --river=2 --leg=3 --rowers=crates --mood=1 --out=_pair
```

What trouble costs, without pictures (`tools/trouble_probe.gd`): the rows of ten voyages, or voyages of pilots who
answer well, buy everybody off, do nothing, or meet nobody:

```
godot --headless --path . -s tools/trouble_probe.gd -- rows 10
godot --headless --path . -s tools/trouble_probe.gd -- never 2 4 gravel,murmur
```

One arm of an island or the piers, with four players, frame by frame (`tools/fork_film.gd`), and what they give and
cost without pictures (`tools/fork_probe.gd`; `map` says how much two voyages share, `trace` follows one arm):

```
godot --path . --fixed-fps 30 --resolution 1280x720 -- --fork=mill --out=_mill
godot --path . --fixed-fps 30 -- --fork=pier --crew=1 --out=_pier
godot --headless --path . -s tools/fork_probe.gd -- map 6
godot --headless --path . -s tools/fork_probe.gd -- coins 3 4 gravel,thunder
godot --headless --path . -s tools/fork_probe.gd -- trace:cave:left 1 4 murmur
```

The funny moments: a bad crew rows the last leg, and every fall, knock, lost crate or landing is taken
frame by frame (`tools/moments.gd`):

```
godot --path . --resolution 1280x720 -- --moments=3 --leg=3
godot --path . --resolution 1280x720 -- --moments=0 --leg=2 --close    only rocks missed by a hand
```

Is the picture calm? `tools/film.gd` films a leg rowed badly at a fixed 30 frames a second and writes
`camera.csv` beside the pictures: where the horizon is on the screen, how the camera turned and what
happened in every frame. Away from falls the horizon should not move more than a few pixels in a second:

```
godot --path . --fixed-fps 30 --resolution 960x540 -- --film=3 --leg=3 --every=3
godot --path . --fixed-fps 30 --resolution 1280x720 -- --film=3 --leg=3 --calm --fall=0    only the first waterfall
godot --path . --fixed-fps 30 --resolution 1280x720 -- --film=4 --leg=3 --calm --wonder    only the whale
godot --path . --fixed-fps 30 --resolution 1280x720 -- --film=0 --leg=1 --calm --bridge    does the boat stay in sight?
```

A whole voyage alone, from the first press to the end panel, with a contract and purchases in every
boatyard (`tools/voyage_tour.gd`); with `--album=8` it reads like a comic. The same for a crew: set
`NET_FULL=1` before `tools\net_test.cmd`, then the captain takes all four legs.
`NET_HANDS=1` lets the guests use both hands and prints what the crew got to do (`TALLY`, `tools/leg_tally.gd`; without the network:
`tools/crew_probe.gd`). `NET_PORT=24811` lets two of them run side by side, `NET_VERBOSE=1` names what is left at the end.
`NET_STAGE=open` rows the open river until the last lifebuoy is gone, `NET_STAGE=king` a stage of the season.

```
godot --path . --resolution 1280x800 -- --voyage=2 --speed=3 --album=8
```

The late game and the demo, as a veteran and as a demo player see them:

```
tools\tour.cmd 1920x1080 late --speed=6       logbook, paints, settings, the last two legs of
                                               Icebell Inlet and Corkscrew Run on wild with a
                                               contract, pause, the end panels (out\late)
tools\tour.cmd 1920x1080 demo --speed=6 --demo   the demo to its end, wishlist, menu after
```

The first minutes of a new player, who loads and rows badly, as a picture book:

```
tools\first_minutes.cmd [WxH] [language] [minutes]      out\first
```

It also takes a picture 0.7 s after the end of every leg (`*_arrival`), before the panel opens.

A Steam Deck evening with the pad only (`tools/deck_tour.gd`, d-pad, A, B and Start, never
`grab_focus`):

```
tools\deck.cmd 1280x800 evening [--speed=6]   menu, every modal, hat, settings, a whole voyage
                                              with pause, then leg 1 and the yard of every river
tools\deck.cmd 1280x800 menus [--lang=sk]     only the menus, the crew screen and the settings
tools\deck.cmd 1280x800 fresh [--lang=sk]     first launch: welcome, first river, first boatyard
```

After every press something visible must hold the focus. On every screen it walks the focus
graph of the engine (`Control.find_valid_focus_neighbor`) from the first focus and reports each
focusable control it cannot reach, every text that runs off the screen or out of its panel,
text under 16 px on the real screen, a price or level that covers the name on its card, and keyboard or mouse words while a pad is in use. It
moves to a button along the shortest way the engine offers, so a control that cannot be
reached fails the run. Pictures in `out\deck_<scenario>`, the issues as `DECK ISSUE` lines.

Pages that a normal walk seldom meets, put together from data (`tools/page_tour.gd`), and a whole voyage of four with every
photograph of it and the album at its end (`tools/album_film.gd`; it prints how large the faces are and what a picture costs):

```
godot --path . -- --pages=ways|lost|crew [--lang=sk]            the crossroads; a lost stage that opens the next one
godot --path . -- --photos=<stage 0-11>|river<N> [--lang=sk]   pictures in out\album
```

**No text leaves its card**: `tools/label_check.gd` looks at every picture of every walk and fails it.

The river court has its own film (`tools/court_film.gd`), because all other scripts switch it off
(`has_court` in `playtest_base.gd`): four rowers with chosen errands, a leg, the court. Pictures in `out\court`:

```
godot --path . -- --court=<river> --errands=head,hat,ear,toss --every=6
```

The stations have one too (`tools/station_film.gd`): four rowers, each kept at a place, or `row`. `--close=1` looks from
the side without the HUD. Pictures in `out\places`:

```
godot --path . -- --places=<river> --hold=tiller,pump,pole,cargo --kits=tinker,fisher --step=2 --every=6
```

`tools/netplay.gd` takes `--clumsy` (bad rowing, losing is allowed), and all tools take `--album=N`
(a picture every N game seconds), `--lang=sk` and `--out=SUFFIX`. Host and guest with these
options show what a guest sees on the first evening. The run ends with the number of frames
over 50 ms; saving a picture does not count. `--cheap` draws only the frames that become
pictures (the CI smoke run on a software renderer uses it); frame times are not reported then.

`tools/autoplay.gd` (on `tools/playtest_base.gd`) is attached when the game starts with
`-- --autoplay=smoke`. It sends real key and gamepad events, checks the expected screen
after each step and saves a PNG after `RenderingServer.frame_post_draw`. The smoke tour:
menu, hat, settings, Slovak, crew screen (hosting), a whole solo voyage (one crate carried
by hand with keys, the rest by the `AutoPilot`), pause, result, boatyard purchases, leave
and Continue from the save, the win screen, then a forced loss (the boat going down, then
the end panel) and the quit dialog.
`--speed=N` runs the game faster between screenshots, `--demo` plays the demo cut.
The `fog` scenario also proves the rule of the marsh (`tools/fog_check.gd`): at three frozen
moments it draws the picture of a rower without the wisp with and without the stumps behind
the fog, and no pixel may differ. Taking the near stumps away has to change it, so the check
is known to see. `--leg` and `--river` count from 0.

It needs a real window (not `--headless`) and uses its own settings and save files. Exit
code 0 and the line `AUTOPLAY OK` mean every step saw what it expected.

The screenshots are for looking at. After any visible change open them and check: nothing
clipped or overlapping at 1280x800, focus ring visible, text readable, hints match the
device. `out/` is ignored by git and by Godot (`out/.gdignore`).

A whole crew in one window (`tools/crew_evening.gd`): the captain's screen, the other seats are real guests of the session whose
oars pilots hold. Every event is printed with its second.

```
godot --path . -- --evening=12 --speed=4 --album=5      twelve minutes of four beginners (tools/beginner_pilot.gd), a picture every 5 s
godot --path . -- --evening=3 --rowers=friends --crew=2 --river=3 --leg=2      people who can row, one leg
godot --path . -- --evening=3 --sound --river=3 --leg=3      records every bus as a wav file, silent on the speakers
```

The own stroke has a bus of its own in the recording (`Cue.wav`), so it can be compared with everything else.

## Network test (2 to 4 processes)

```
tools\net_test.cmd                                windowed, screenshots in out\host, out\guest1
tools\net_test.cmd --headless                     host and one guest (tools/net_test.sh on Linux)
tools\net_test.cmd --headless 4 3 120 20 2        speed, guests, round trip ms, jitter ms, loss %
tools\net_test.cmd --headless 1 3 120 20 2        the same in real time, for honest numbers
tools\net_test.cmd --headless 4 3 120 20 2 5 3    only leg 4 of river 6 (river, leg from 0)
```

Starts real instances of the game (`--netplay=host`, `--netplay=guest1` to `guest3`,
`tools/netplay.gd`). The host opens an ENet lobby on localhost, the guests join, all sit
down and every process rows its own seat. They play the demo voyage (two legs with the
boatyard between). With a round trip, jitter or loss every process holds back and drops
what it receives (`NetConditions`). Each writes `out/<role>/track.csv`;
`tools/net_compare.gd` then requires that

- every process reached the end of the last leg and saw its last picture,
- snapshots with the same leg and tick hold the same boat position on all sides,
- the own stroke of a guest was on its screen within 2 frames of the button,
- the own character stays close to where the host has it,
- the boat on a guest's screen is within a tolerance of the host's at the same wall clock
  moment. The tolerance grows with the round trip and with the speed of the run,
- the same after a guest's frame of 150 ms or more, counted apart. The picture on the screen when such a
  frame ends is the one from before it, so "while frozen" allows the tolerance plus what the fastest boat
  makes in that frame (7.5 m/s), and "within 300 ms after a freeze" that extra shrinks evenly to nothing.
  From 300 ms on the ordinary limit holds again.

Every log ends with the frames over 250 ms of the whole voyage, panels included, and where they were.

When a limit is close, `net_compare.gd` prints where the worst moment was and the longest frame of both
processes before it. At `--speed=4` a frame of 65 ms is a quarter of a second of game time, so a busy
PC can break the limit of the boat by itself: repeat the seed at speed 1 before looking for a drift.

The dice of the bad line are seeded: `--dice=N` after the other arguments of a process gives the same
kind of losses again, and every log ends with the snapshots its line lost. That is how the lost end
of a leg was found (dice 6 at 2 % loss); `test/integration/crew_end_test.gd` loses every loose packet
at the end of a leg and still wants the finish on the guest's screen.

It prints bytes sent and received and frame times. The same parts are covered in one
process by `test/unit/guest_prediction_test.gd` (a host and a guest with 120 ms between
them), `test/unit/net_test.gd` and `test/integration/game_flow_test.gd`.

## Crew trouble test

```
tools\net_trouble.cmd                 perfect line
tools\net_trouble.cmd 120 20 2        round trip ms, jitter ms, loss %
tools\net_trouble.cmd 120 20 2 "" 5   the same on the last river (port, river from 0)
tools\net_trouble.cmd 120 20 2 "" 4 stalls    only the second act ("trouble": only the first)
```

`tools/net_trouble_run.gd` starts six real processes of the game (`tools/net_trouble.gd`) one
after the other and reads their logs (`out/trouble_<role>.log`). A guest kills its own
process on the river without a goodbye, a duck must take the oar. The same player starts the
game again with the same save, presses the way back in the menu and must sit in the same seat.
Another guest joins while the boat is moving, loses the line and must come back by itself. A
third speaks an old protocol and must be told the host's version. A fourth is thrown out and
must stay out. At last the host leaves and all guests must be told so. Takes a little over a
minute. The bad line is applied to the game's messages, not to the ENet handshake.

The second act (`tools/net_stalls.gd`, logs in `out/stalls_<role>.log`) is a crew of four on a voyage of
four short legs in which machines really stand still (`OS.delay_msec`), as they do on a busy PC:

| Where | Who | How long |
| --- | --- | --- |
| dock, boatyard, the frame in which a leg changes, river | host | 8, 9, 8 and 16 s |
| the frame in which a leg changes | all four | 6 s |
| river | one guest, then all three | 8 s |
| boatyard | one guest | 10 s |
| river | one guest | 34 s |
| the frame in which a leg changes | one guest | the line is cut |

The guests are not connected to the host but to `tools/lossy_relay.gd`, which loses 1 % of all datagrams and,
on purpose, the first big one after every freeze of the host: the news of the next leg. ENet itself has to
repeat them (the bad line of the game's own options only holds back what has already arrived). A run in which
no news was lost counts as failed, it would prove nothing. `test/unit/net_stall_test.gd` has the same
causes one by one in 15 seconds.

Everybody must be in the right seat and in step with the host within 6 s of the end of a stall, see the
win, and know the same coins, hull, parts and crates at the end of every leg as the host. Only the 16 s,
the 34 s and the cut may cost a connection, and the host may not send anything to a peer that is gone.
Takes about four minutes.

The third act (`tools/net_handover.gd`, logs in `out/handover_<role>.log`) loses the captain, once by default and in every
combination on request:

```
tools\net_trouble.cmd 120 20 2 "" 0 handover river,dock,yard,join,leave,close 2,3,4
tools\net_trouble.cmd 120 20 2 "" 3 handover arm,throw 3       in an arm, and with a crate in the air
```

The captain ends its own process without a word (on the river, at the dock, in the boatyard right after a purchase, in the moment in
which the last guest comes aboard) leaves through the menu or closes the window (its process must end without an error). The others must row on under the first guest within 10 s (6 s after a
goodbye) at the same leg, with the same coins, parts and load and at most 14 m further back. Then the first captain starts the game
again, takes "Back to your crew" and must get its seat, and then the second captain dies, too. What each player saw has the clock of
the machine, so the seconds in the report are from the last word of the old captain to the first new picture of the last guest.
With the environment variable `EYES=bob,cid` these players get a window and save a picture every half second into `out/<role>`,
named by the clock, to see the handover as a guest sees it. What cannot be tested here, two real Steam accounts, is written down
step by step in `steam-two-accounts.md`.
`test/unit/handover_test.gd` has the same in one process, with a frozen captain and two boats of one crew,
`test/unit/lobby_handover_test.gd` the Steam way with a lobby that is made up.

## Balance test

`test/unit/balance_test.gd` plays seeded voyages with `AutoPilot` crews. Good crews win,
sloppy crews lose cargo, payouts stay in the range the boatyard prices assume. The
comparison that matters most: a crew that rows on one beat (`Style.TOGETHER`) against one
that pulls whenever it likes (`Style.CHAOS`). The chaotic crew must bump at least twice as
often, sit sideways, lose more cargo and earn much less, and still usually arrive.

For tuning, the same crews with all numbers:

```
godot --headless --path . -s res://tools/sim_probe.gd -- [voyages] [river] [sloppy] [players] [talk|silent] [style]
```

The styles are NORMAL, TOGETHER, CHAOS (rows when it likes) and MASH (hammers the button and
never steers). "stuck" lists the places where the boat made less than 4 m in 20 seconds.

How the time passes: seconds at the dock, seconds pinned to a bank and how long nothing worth looking at
happens, for four kinds of crews:

```
godot --headless --path . -s res://tools/pace_probe.gd -- [runs] [river|all] [players] [legs]
```

Whether the boat keeps moving: the time of every river, and how much of it the boat makes less than 1.5 m/s
down the river, at the ice, on land or in open water. For a boat with one person no crawl may last 8 s:

```
godot --headless --path . -s res://tools/lively_probe.gd -- [runs] [players] [river|all]
```

What one stroke of one rower does to the boat in the first moments, against the same leg without that stroke. This is
all that a prediction of the boat could show a guest earlier (see `architecture.md`):

```
godot --headless --path . -s res://tools/stroke_probe.gd -- [strokes per river] [players]
```

Cargo and hull per leg of one river on one difficulty, to compare a last leg with the legs
before it (each leg alone from a bare boat, and inside whole voyages with the boatyard):

```
godot --headless --path . -s res://tools/leg_probe.gd -- [runs] [river id] [gentle|normal|wild] [careful|clumsy]
```

Whose fault was it, without a picture: how often an errand can be done, what errands and pranks cost in crates,
how long the court takes and how many bytes it sends (`ErrandPilot` does the errands, the others point):

```
godot --headless --path . -s res://tools/fault_probe.gd -- [runs] [players] [errands]
```

The third word (`fisher,overboard`) gives only these, one a leg, to judge the ones that the draw brings too rarely.

The four stations and the kits ([stations.md](stations.md)): what the stations save against a crew that only rows and how
long everybody is where, and what a leg earns with each of the 15 pairs:

```
godot --headless --path . -s res://tools/station_probe.gd -- [runs] [players, 0 for 2 to 4]
godot --headless --path . -s res://tools/kit_probe.gd -- [runs] [players] [from pair] [to pair]
```

Numbers of 0.9.6 are in `docs/plan.md`.

## Performance bench

```
tools\bench.cmd [frames] [WxH] [--river=N] [--quality=0] [--census]
```

`tools/bench.gd` opens the last leg of the hardest river with every add-on bought, rows
it with the `AutoPilot`, turns vsync off and prints average, p95 and worst frame time,
the renderer, `Performance` monitors, triangles, video memory and the cost of one sim tick. `--census` lists
the triangles in front of the camera by kind of thing. Measured numbers are kept in
[plan.md](plan.md).

```
tools\hitches.cmd [river] [WxH] [--quality=0]
```

`tools/hitches.gd` prints the load times and every frame over 50 ms from the menu to the pay slip,
with the pipelines compiled in it. Start it with `APPDATA` set to an empty folder to be a machine
that never saw the game.

**0.19.0 costs more while somebody makes trouble.** 0.18.0 and 0.19.0 by turns, 1920x1080, vsync off, on a PC with other work running:

| Graphics | mean 0.18.0 / 0.19.0 | p95 |
| --- | --- | --- |
| High (rivers 2 and 5) | 4.12 / 4.26 ms | 5.34 / 5.50 ms |
| Medium | 3.76 / 3.66 ms | 5.49 / 5.02 ms |
| Low, two rounds of river 2 | 2.00 / 2.66 ms | 2.71 / 3.76 ms |
| Low, three rounds of river 2 later | 3.16 / 3.73 ms | 4.66 / 5.71 ms |
| Compatibility | 4.37 / 4.39 ms | 6.11 / 6.19 ms |

The two builds do not row the same stretch in the same number of frames, so the size of the difference on Low is uncertain. Inside one process, with the
characters switched off and on every 40 frames, they cost 0.26 to 0.41 ms on Low while one is near (p95 0.29 to 0.49 ms, four runs) and -0.04 to 0.14 ms while nobody is, which is the noise.
About 0.12 ms of it is their script (poses, the floats of the net), the rest was not taken apart; drawing them is the likely part. It is on the list for the
finish pass in [plan.md](plan.md).

**0.20.0 costs the same within the noise.** 0.19.0 and 0.20.0 by turns on rivers 2 and 3, 1920x1080, vsync off, other work running on the PC:

| Graphics | mean 0.19.0 / 0.20.0 | p95 |
| --- | --- | --- |
| High | 3.62 / 3.62 ms | 4.47 / 4.48 ms |
| Low | 2.29 / 2.26 ms | 3.14 / 3.04 ms |
| Compatibility, first round | 4.08 / 4.02 ms | 5.61 / 5.30 ms |
| Compatibility, second round | 4.49 / 4.99 ms | 6.39 / 7.15 ms |

In Compatibility the first cave of a voyage stopped the picture for 240 ms at its mouth, when the lamp at the bow came on and the materials had to learn its
light. `ForkView.REHEARSAL` lets the lamp burn unseen behind the curtain of a leg with a cave; with an empty shader cache `tools/hitches.gd` then finds
no frame over 50 ms on the river, in Compatibility and in Forward+ (two runs each).

## Music

`test/unit/music_engine_test.gd` and `music_book_test.gd` render the music and measure it;
`tools\music_export.cmd` writes it to `out\music` to listen to and look at. See
`docs/music.md`, also for what these checks cannot tell.

## CI

`.github/workflows/ci.yml` on every push to `main` and every pull request (Ubuntu,
`chickensoft-games/setup-godot@v2`, Godot 4.7.2 without .NET, export templates included):

1. `gdformat --check`, `gdlint`
2. import, type check, all tests headless, network tests (2 processes, then 4 with 120 ms and loss), crew trouble,
   coverage report
3. export Windows and Linux (full and demo), start the Linux build headless for 120 frames
4. upload test reports and builds as artifacts

A second job runs the autoplay smoke under `xvfb` at 1280x800 and uploads the screenshots.
It uses software rendering and is marked `continue-on-error`: it informs, it does not block.
