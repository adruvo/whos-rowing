# Who's Rowing?

Online co-op physics comedy for 2 to 4 friends: one boat, every player has exactly one
oar, nobody rows in rhythm. The boat spins, slams into rocks and the cargo flies
overboard. Also playable alone with rubber duck bot rowers.

Godot 4.7.2 (standard build), GDScript only, statically typed. PC (Windows, Linux).
Status: early, six rivers playable. Design: [docs/gdd.md](docs/gdd.md), what is next and what is
weak: [docs/plan.md](docs/plan.md).

## What is playable

- Main menu over a live river: Row solo, Continue, Play with friends, hat, settings.
- The river season: a map with twelve stages from the harbour to the sea, each with a client, a rule and three seals, and a
  big one at the end of every chapter. Whoever is served moves into the harbour and opens something ([docs/season.md](docs/season.md)).
- The open river: an endless voyage that mixes all of it anew, two ways at every crossroads, two lifebuoys, and a river of
  the week that is the same for every crew ([docs/open-river.md](docs/open-river.md)).
- A long voyage of four legs (two in the demo): load crates at the dock, row down a seeded
  river (calm, rocks, rapids, gorge, low bridge, waterfall), get paid for what is left,
  take two of six kits further, win or sink, play again.
- Four places with one button each: tiller, pole, pump and the crates. Two carry the boat with both oars
  while two work ([docs/stations.md](docs/stations.md)).
- Crew: walk on deck, fall in, swim, climb back, carry and fish out crates.
- Multiplayer for 2 to 4, host-authoritative: direct address (ENet) or Steam lobby for
  friends or by invite. Late join, way back after a crash, kick, saved crew voyages. No own
  servers.
- Murmur Marsh: one rower sees the way through the fog and has to say it. Call wheel,
  pointing, optional push to talk voice over Steam.
- Secret errands, hands on friends (hats, crates on heads, a horn in the ear) and after the leg the river court:
  up to three photographs, everybody points at somebody, the guilty one rows on with a bucket on the head.
- Islands with two arms and a signpost, and piers where a crate is thrown to whoever waits for it
  ([docs/forks.md](docs/forks.md)).
- Trouble on the river: beavers, a goose, a toll troll, two brothers with a hook, their net and a kraken. All of them want a
  crate, and all of them can be beaten by two who talk to each other ([docs/trouble.md](docs/trouble.md)).
- Living cargo (goat, soda, ice, egg, bowling balls), water to bail, contracts.
- English and Slovak, keyboard + mouse and gamepad.

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Row (press in rhythm, hold to brace) | Space | A or right trigger |
| Back-paddle | Shift | X or left trigger |
| Walk / swim | WASD or arrows | left stick or D-pad |
| Sit down / stand up | E | Y |
| Grab / put down | F | B |
| Calls: hold, push, let go | Q | LB |
| Look there | C or middle mouse button | right stick click |
| Talk (when voice is on) | V | left stick click |
| Shout / honk | H | RB |
| Read the secret letter (hold) | Tab | View |
| Pause | Esc | Start |

## Requirements

- Godot 4.7.2 standard build. The scripts look in
  `%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64\`; set `GODOT_BIN` to the console
  executable if it is elsewhere.
- Python 3.9+ and `pip install "gdtoolkit==4.5.0"` for lint.
- Godot 4.7.2 export templates for Windows and Linux to export.
- `tools\fetch_godotsteam.cmd` once per clone for the Steam libraries (not in git).

## Commands

```
tools\lint.cmd                    format check, lint, type check
tools\run_tests.cmd --headless    all tests (exit code 0 = green)
tools\coverage_report.cmd         every non-view class has a test
tools\net_test.cmd                host + guest processes on localhost, compared
tools\net_trouble.cmd             crash, late guest, cut line, kick, frozen machines with real processes
tools\autoplay.cmd                scripted playtest, screenshots in out\smoke
tools\autoplay.cmd 1280x800       the same at Steam Deck size
tools\bench.cmd                   frame time of the busiest leg and sim cost per tick
tools\hitches.cmd                 load times and frames over 50 ms, menu to pay slip
tools\export.cmd                  Windows + Linux builds in build\
tools\export.cmd demo             demo builds (feature tag "demo")
```

Run the game: open the project in Godot and press F5, or `godot --path .` from the
repository root. `-- --demo` runs the demo cut. Set `NO_STEAM=1` to run without Steam.

Two players on one PC: start the game twice, Play with friends, Host in one window and
Join `127.0.0.1` in the other.

## Documentation

- [docs/gdd.md](docs/gdd.md): the game design
- [docs/whose-fault.md](docs/whose-fault.md): secret errands, pranks and the river court
- [docs/playtest.md](docs/playtest.md): the first evening with a friend, one page
- [docs/plan.md](docs/plan.md): done, weak spots, next steps, proximity voice backlog
- [docs/architecture.md](docs/architecture.md): layers, rules, how the pieces connect
- [docs/testing.md](docs/testing.md): tests, lint, visual playtest, network test, bench, CI
- [docs/steam-integration.md](docs/steam-integration.md): GodotSteam, lobbies, what is verified
- [docs/release.md](docs/release.md): Steam demo, SteamPipe, what needs the owner's accounts
- [CLAUDE.md](CLAUDE.md): conventions for coding agents
