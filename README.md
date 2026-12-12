# Godot Game Template

Shared starting point for small commercial games. Godot 4.7.2 (standard build), GDScript
only, statically typed. A new game starts as a copy of this repository:
see [docs/new-game.md](docs/new-game.md).

## What is inside

- **Testable rules**: `src/sim/` holds pure `RefCounted` rules with a seeded RNG wrapper and
  a fixed tick helper. The placeholder game proves the loop menu -> game -> pause -> menu.
- **Save**: versioned JSON with a migration chain, atomic write, backup and recovery.
- **Settings**: volumes, window mode, vsync, UI scale, language, reduced motion, screen
  shake, color-safe palette, input remapping. Applied at boot.
- **Platform**: one interface for achievements, stats, DLC ownership, leaderboards and a
  hosted item store. Local `NullBackend` everywhere, `SteamBackend` adapter for GodotSteam
  (binaries not included).
- **Store**: `Entitlements` answers `is_full_game()`, `owns_dlc(id)`, `owns(product)`. Premium
  + demo + DLC on Steam, free with one unlock purchase on mobile.
- **UI**: themed main menu, settings, pause menu, confirm dialog, toast and scene fade, all
  usable with keyboard, gamepad, mouse and touch, with input glyph hints.
- **Audio**: Master / Music / SFX / UI buses, pooled players, placeholder sounds generated
  in code.
- **Juice**: tween presets, screen shake, hit-stop, object pool.
- **Localization**: English and Slovak from one CSV.
- **Tooling**: gdUnit4 tests, gdtoolkit lint, type check, coverage report, scripted visual
  playtest with screenshots, performance bench, export scripts, GitHub Actions CI,
  SteamPipe templates.

## Requirements

- Godot 4.7.2 standard build. The scripts look in
  `%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64\`; set `GODOT_BIN` to the console
  executable if it is elsewhere.
- Python 3.9+ and `pip install "gdtoolkit==4.5.0"` for lint.
- Godot 4.7.2 export templates for Windows and Linux to export.

## Commands

```
tools\lint.cmd                    format check, lint, type check
tools\run_tests.cmd --headless    all tests (exit code 0 = green)
tools\coverage_report.cmd         every non-view class has a test
tools\autoplay.cmd                scripted playtest, screenshots in out\autoplay
tools\autoplay.cmd 1280x800       the same at Steam Deck size
tools\bench.cmd 5000              performance bench with 5000 pooled objects
tools\export.cmd                  Windows + Linux builds in build\
tools\export.cmd demo             demo builds (feature tag "demo")
```

Run the game: open the project in Godot and press F5, or
`godot --path .` from the repository root.

## Documentation

- [docs/architecture.md](docs/architecture.md): layers, rules, how the pieces connect
- [docs/testing.md](docs/testing.md): tests, lint, visual playtest, bench, CI
- [docs/release.md](docs/release.md): Steam demo and DLC, SteamPipe, leaderboards, item
  store, Google Play unlock, what needs the owner's accounts
- [docs/new-game.md](docs/new-game.md): exact steps to start a new game from the template
- [CLAUDE.md](CLAUDE.md): conventions for coding agents

## Third party

- [gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) 6.2.3, MIT, in `addons/gdUnit4`
- [Outfit](https://github.com/Outfitio/Outfit-Fonts) font, SIL Open Font License 1.1,
  license in `assets/fonts/OFL.txt`

## License

All rights reserved. See [LICENSE](LICENSE).
