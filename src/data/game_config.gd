class_name GameConfig
extends RefCounted
## The one place for ids a forked game must change. See docs/new-game.md.

## Used for file names and logs. Lower snake case.
const GAME_ID: String = "whos_rowing"

## Steam app id of the full game. 480 is Valve's public test app (Spacewar).
const STEAM_APP_ID: int = 480

## Steam DLC app ids by the id used in game code.
const DLC_APP_IDS: Dictionary[String, int] = {
	"supporter_pack": 0,
}

## Mobile: the single non-consumable product that unlocks the full game.
const FULL_UNLOCK_PRODUCT: String = "full_game_unlock"

## Store items sold through the IapBackend. Value is the Steam Inventory item definition id.
## Every item has fixed, known content. No paid random rewards.
const STORE_ITEMS: Dictionary[String, int] = {
	"cosmetic_pack_1": 100,
}

## Leaderboard names exactly as created in Steamworks.
const LEADERBOARD_DAILY: String = "daily_seed"

## Achievement and stat api names exactly as created in Steamworks.
const ACHIEVEMENT_FIRST_PICKUP: String = "ACH_FIRST_PICKUP"
const STAT_PICKUPS: String = "stat_pickups"
const STAT_RUNS: String = "stat_runs"

const SUPPORTED_LOCALES: PackedStringArray = ["en", "sk"]
