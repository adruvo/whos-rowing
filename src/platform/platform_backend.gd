class_name PlatformBackend
extends RefCounted
## Interface to the store platform the game runs on (Steam, or nothing).
##
## Game code talks to Platform.backend and never to a platform SDK. Requests that need the
## network answer through signals; connect before calling. Subclasses override everything.

## Result of submit_score. global_rank is 0 when unknown.
signal score_submitted(board: String, success: bool, global_rank: int)
## Result of fetch_top / fetch_around_player.
signal leaderboard_received(board: String, entries: Array[LeaderboardEntry], success: bool)
## Result of list_store_items.
signal store_items_received(items: Array[StoreItem])
## A purchase started with start_purchase ended. success means the item is now owned.
signal purchase_finished(item_def_id: int, success: bool)
## owned_items() changed (purchase, grant, refresh).
signal inventory_changed

var _no_lobby: PlatformLobby
var _no_voice: PlatformVoice


func backend_name() -> String:
	return "base"


## Returns false when the platform is not usable; the factory then falls back.
func initialize() -> bool:
	return false


func shutdown() -> void:
	pass


## Called every frame by the Platform autoload (SDK callbacks).
func tick() -> void:
	pass


func player_id() -> String:
	return ""


func player_name() -> String:
	return ""


# Achievements and stats


func unlock_achievement(_id: String) -> bool:
	return false


func is_achievement_unlocked(_id: String) -> bool:
	return false


func set_stat_int(_id: String, _value: int) -> bool:
	return false


func get_stat_int(_id: String) -> int:
	return 0


func set_stat_float(_id: String, _value: float) -> bool:
	return false


func get_stat_float(_id: String) -> float:
	return 0.0


## Convenience: read, add, write. Returns the new value.
func add_stat_int(id: String, amount: int) -> int:
	var value: int = get_stat_int(id) + amount
	set_stat_int(id, value)
	return value


## Sends changed stats and achievements to the platform. Call at checkpoints, not per frame.
func store_stats() -> bool:
	return false


# Ownership


func owns_dlc(_dlc_app_id: int) -> bool:
	return false


# Leaderboards


## keep_best true keeps the player's best score, false always overwrites.
func submit_score(
	_board: String,
	_score: int,
	_details: PackedInt32Array = PackedInt32Array(),
	_keep_best: bool = true
) -> void:
	pass


func fetch_top(_board: String, _count: int = 10) -> void:
	pass


func fetch_around_player(_board: String, _before: int = 4, _after: int = 4) -> void:
	pass


# Store (item inventory hosted by the platform, no own server)


func has_store() -> bool:
	return false


func list_store_items() -> void:
	pass


func start_purchase(_item_def_id: int) -> void:
	pass


## Item definition id to owned quantity.
func owned_items() -> Dictionary[int, int]:
	return {}


func refresh_inventory() -> void:
	pass


# Store page, presence, co-op lobby


## Opens the store page of an app (0 = this game) in the platform overlay or the browser.
## False when the platform has no store page to show.
func open_store_page(_app_id: int = 0) -> bool:
	return false


## Text other players see next to the player's name. Keys are platform defined.
func set_rich_presence(_key: String, _value: String) -> bool:
	return false


func clear_rich_presence() -> void:
	pass


## Lobby and network session for co-op. Never null; ask is_available() first.
func lobby() -> PlatformLobby:
	if _no_lobby == null:
		_no_lobby = PlatformLobby.new()
	return _no_lobby


## Microphone and voice codec. Never null; ask is_available() first.
func voice() -> PlatformVoice:
	if _no_voice == null:
		_no_voice = PlatformVoice.new()
	return _no_voice
