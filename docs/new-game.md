# Starting a new game from this template

Follow the steps in order. Search the project for `Game Template`, `GameTemplate` and
`game_template` at the end; nothing should be left.

## 1. Copy the repository

Create the new repository from this one (GitHub "Use this template", or clone and push to a
new remote). Do not fork with shared history if the games are unrelated products.

```
git clone https://github.com/adruvo/godot-game-template.git my-game
cd my-game
git remote set-url origin https://github.com/adruvo/my-game.git
```

## 2. Rename

| Where | What to change |
| --- | --- |
| `project.godot` | `config/name`, `config/custom_user_dir_name` (save folder name), `config/version` |
| `src/data/game_config.gd` | `GAME_ID` |
| `export_presets.cfg` | the four `export_path` values, `application/product_name`, `application/file_description` |
| `tools/export.cmd` | output file names (`GameTemplate.exe`, `GameTemplate.x86_64`, demo names) |
| `.github/workflows/ci.yml` | the same output file names in the export and run steps |
| `ci/steam/*.vdf` | nothing to rename, only ids (next step) |
| `locale/strings.csv` | `GAME_TITLE`, `GAME_TAGLINE` |
| `README.md`, `LICENSE` | name, year, owner |

Changing `custom_user_dir_name` changes where saves and settings live. Do it before the
first public build and never after.

## 3. Ids

All ids are in `src/data/game_config.gd`:

- `STEAM_APP_ID`: the Steam app id (480 is Valve's test app; fine until the real one exists).
- `DLC_APP_IDS`: game code id to Steam DLC app id.
- `FULL_UNLOCK_PRODUCT`: product id of the mobile unlock, the same id as in Google Play.
- `STORE_ITEMS`: game code id to Steam Inventory item definition id.
- `LEADERBOARD_DAILY`, achievement and stat names: exactly as created in Steamworks.

Then replace the placeholder ids (1000000 and up) in `ci/steam/*.vdf` and
`ci/steam/inventory_itemdefs.example.json`. See `docs/release.md`.

## 4. Delete the placeholder game

- `src/sim/placeholder_sim.gd` and `test/unit/placeholder_sim_test.gd`
- `src/game/` (game.tscn, game.gd, field_view.gd) and `test/integration/game_flow_test.gd`
- the placeholder achievement and stat names in `GameConfig`
- in `locale/strings.csv`: the `GAME_GOAL` row and other rows only the placeholder used

Keep `SceneRouter.GAME` pointing at the new game scene. Keep the pattern: the view owns a
`FixedTick`, steps a sim from `src/sim/`, and never holds rules itself.

## 5. Make the first real things

1. Write the sim in `src/sim/` with unit tests first. Use `SimRng`, never global random.
2. Build the game view in `src/game/`. Open the pause menu the way `game.gd` did:
   `UiOverlay.open(content, PauseMenu.new(), self)` with the tree paused.
3. Shape the save: edit `SaveMigrations.defaults()`. If the template's v1 to v3 history is
   not wanted, reset to a single version 1 with one fixture before the first release. After
   a release, only add versions.
4. Change the look in `src/ui/theme/palette.gd` and `theme_builder.gd`, run
   `tools\build_theme.cmd`, commit the regenerated `main_theme.tres`.
5. Replace the generated sounds: `Audio.register(&"ui_click", preload(...))` and so on.
6. Extend `tools/autoplay.gd` so the smoke walk covers the new game, then look at the
   screenshots.

## 6. Check

```
tools\lint.cmd
tools\run_tests.cmd --headless
tools\coverage_report.cmd
tools\screenshots.cmd
tools\export.cmd
```

All green, screenshots reviewed at 1920x1080, 1280x800 and ultrawide, then push and check
the Actions run.

## What not to delete

`src/core`, `src/data` (except game specific keys), `src/platform`, `src/store`,
`src/autoload`, `src/ui`, `tools`, `test/unit` for those folders, `addons/gdUnit4`,
`assets/fonts/OFL.txt` (the font license must ship with the font).
