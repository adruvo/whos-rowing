# gdlint: disable=function-name,max-public-methods
class_name FakeSteam
extends RefCounted
## Stand-in for the GodotSteam 4.24 singleton: the same method names, argument order, return
## shapes and signal signatures as the real extension (checked against its ClassDB and
## source, and through tools\steam_check.cmd). Lets SteamBackend and SteamLobby be tested
## without Steam. Like the real thing, answers to requests arrive in run_callbacks().

signal leaderboard_find_result(leaderboard_handle: int, found: int)
signal leaderboard_score_uploaded(success: bool, this_handle: int, this_score: Dictionary)
signal leaderboard_scores_downloaded(
	message: String, leaderboard_handle: int, leaderboard_entries: Array
)
signal inventory_result_ready(result: int, inventory_handle: int)
signal inventory_full_update(inventory_handle: int)
signal inventory_start_purchase_result(result: String, order_id: int, transaction_id: int)
signal inventory_request_prices_result(result: int, currency: String)
signal lobby_created(connect: int, lobby_id: int)
signal lobby_joined(lobby: int, permissions: int, locked: bool, response: int)
signal lobby_chat_update(lobby_id: int, changed_id: int, making_change_id: int, chat_state: int)
signal lobby_kicked(lobby_id: int, admin_id: int, due_to_disconnect: int)
signal join_requested(lobby_id: int, steam_id: int)

const STEAM_ID: int = 76561190000000001
const FRIEND_ID: int = 76561190000000002
const NEW_LOBBY_ID: int = 109775240000000001

## Property of the real singleton: how many detail ints a downloaded entry carries.
var leaderboard_details_max: int = 0

var init_status: int = 0
var init_app_ids: Array[int] = []
var callbacks_run: int = 0
var calls: PackedStringArray = PackedStringArray()
var achievements: Dictionary[String, bool] = {}
var stats: Dictionary[String, float] = {}
var dlc: Array[int] = []
var boards: Dictionary[String, int] = {"daily_seed": 11}
var rows: Array[Dictionary] = []
var items: Dictionary[int, int] = {}
var prices: Dictionary[int, int] = {100: 499, 999: 100}
var prices_result: int = 1
var purchase_starts: bool = true
var purchase_completes: bool = true
var destroyed: Array[int] = []
var overlay_enabled: bool = false
var rich_presence: Dictionary[String, String] = {}
var lobby_create_result: int = 1
var lobby_enter_response: int = 1
var lobby_owner: int = STEAM_ID
var lobby_members: Array[int] = []
var lobby_data: Dictionary[String, String] = {}
var left_lobbies: Array[int] = []
var lobby_type: int = -1
var lobby_joinable: bool = true
var friends: Array[int] = [FRIEND_ID]
var voice_recording: bool = false
## Compressed voice the microphone has ready.
var voice_ready: PackedByteArray = PackedByteArray()
var shut_down: bool = false

var _next_handle: int = 1
var _results: Dictionary[int, Array] = {}
var _queue: Array[Callable] = []


func steamInitEx(app_id: int = 0, _embed_callbacks: bool = false) -> Dictionary:
	calls.append("steamInitEx")
	init_app_ids.append(app_id)
	return {"status": init_status, "verbal": "fake"}


func steamShutdown() -> void:
	calls.append("steamShutdown")
	shut_down = true


func getSteamID() -> int:
	return STEAM_ID


func getPersonaName() -> String:
	return "Fake Player"


func getFriendPersonaName(steam_id: int) -> String:
	return "Fake Player" if steam_id == STEAM_ID else "Rival %d" % steam_id


## Delivers what was queued before this call; answers queued meanwhile wait for the next.
func run_callbacks() -> void:
	callbacks_run += 1
	var batch: Array[Callable] = _queue.duplicate()
	_queue.clear()
	for callback: Callable in batch:
		callback.call()


func setAchievement(achievement_name: String) -> bool:
	achievements[achievement_name] = true
	return true


func clearAchievement(achievement_name: String) -> bool:
	achievements[achievement_name] = false
	return true


func getAchievement(achievement_name: String) -> Dictionary:
	return {"ret": true, "achieved": achievements.get(achievement_name, false)}


func setStatInt(stat_name: String, value: int) -> bool:
	stats[stat_name] = float(value)
	return true


func getStatInt(stat_name: String) -> int:
	var value: float = stats.get(stat_name, 0.0)
	return int(value)


func setStatFloat(stat_name: String, value: float) -> bool:
	stats[stat_name] = value
	return true


func getStatFloat(stat_name: String) -> float:
	return stats.get(stat_name, 0.0)


func storeStats() -> bool:
	calls.append("storeStats")
	return true


func isDLCInstalled(dlc_id: int) -> bool:
	return dlc.has(dlc_id)


func findLeaderboard(leaderboard_name: String) -> void:
	calls.append("findLeaderboard:" + leaderboard_name)
	if boards.has(leaderboard_name):
		_queue.append(leaderboard_find_result.emit.bind(boards[leaderboard_name], 1))
	else:
		_queue.append(leaderboard_find_result.emit.bind(0, 0))


func uploadLeaderboardScore(
	score: int,
	keep_best: bool = true,
	details: PackedInt32Array = PackedInt32Array(),
	this_leaderboard: int = 0
) -> void:
	calls.append("upload:%d:%s" % [score, keep_best])
	rows.append({"score": score, "steam_id": STEAM_ID, "global_rank": 1, "details": details})
	var result: Dictionary = {
		"score": score, "score_changed": 1, "global_rank_new": 1, "global_rank_prev": 0
	}
	_queue.append(leaderboard_score_uploaded.emit.bind(true, this_leaderboard, result))


func downloadLeaderboardEntries(
	start: int, end: int, type: int = 0, this_leaderboard: int = 0
) -> void:
	calls.append("download:%d:%d:%d" % [start, end, type])
	var entries: Array = []
	for row: Dictionary in rows:
		var entry: Dictionary = row.duplicate()
		entry["ugc_handle"] = 0
		# The real extension leaves "details" out unless leaderboard_details_max is set.
		if leaderboard_details_max <= 0:
			entry.erase("details")
		entries.append(entry)
	_queue.append(leaderboard_scores_downloaded.emit.bind("", this_leaderboard, entries))


func loadItemDefinitions() -> bool:
	calls.append("loadItemDefinitions")
	return true


## Returns the handle at once; the result arrives later, as in Steam.
func getAllItems() -> int:
	calls.append("getAllItems")
	var handle: int = _new_result(_all_items())
	_queue.append(inventory_full_update.emit.bind(handle))
	_queue.append(inventory_result_ready.emit.bind(1, handle))
	return handle


func getResultItems(this_inventory_handle: int = 0) -> Array:
	if destroyed.has(this_inventory_handle):
		return []
	return _results.get(this_inventory_handle, [])


func destroyResult(this_inventory_handle: int = 0) -> void:
	destroyed.append(this_inventory_handle)


func startPurchase(purchase_items: PackedInt64Array, quantity: PackedInt32Array) -> void:
	calls.append("startPurchase:%d" % purchase_items[0])
	if not purchase_starts:
		_queue.append(inventory_start_purchase_result.emit.bind("failure", 0, 0))
		return
	_queue.append(inventory_start_purchase_result.emit.bind("success", 5, 6))
	if purchase_completes:
		var def_id: int = purchase_items[0]
		var owned: int = items.get(def_id, 0)
		items[def_id] = owned + quantity[0]
		# A finished purchase gives a result with only the new items.
		var bought: Array = [_item_row(def_id, quantity[0])]
		_queue.append(inventory_result_ready.emit.bind(1, _new_result(bought)))


func requestPrices() -> void:
	_queue.append(inventory_request_prices_result.emit.bind(prices_result, "EUR"))


func getItemsWithPrices() -> Array:
	var result: Array = []
	for def_id: int in prices:
		result.append({"item": def_id, "price": prices[def_id], "base_price": prices[def_id]})
	return result


func getItemDefinitionProperty(definition: int, name: String) -> Dictionary:
	if not prices.has(definition):
		return {"property": "", "success": false}
	return {"property": "%s of %d" % [name, definition], "success": true}


func isOverlayEnabled() -> bool:
	return overlay_enabled


func activateGameOverlayToStore(app_id: int = 0, store_flag: int = 0) -> void:
	calls.append("overlayStore:%d:%d" % [app_id, store_flag])


func activateGameOverlayInviteDialog(lobby_id: int) -> void:
	calls.append("overlayInvite:%d" % lobby_id)


func setRichPresence(key: String, value: String) -> bool:
	rich_presence[key] = value
	return true


func clearRichPresence() -> void:
	rich_presence.clear()


func createLobby(new_type: int, max_members: int = 2) -> void:
	calls.append("createLobby:%d:%d" % [new_type, max_members])
	if lobby_create_result != 1:
		_queue.append(lobby_created.emit.bind(lobby_create_result, 0))
		return
	lobby_type = new_type
	lobby_owner = STEAM_ID
	lobby_members = [STEAM_ID]
	_queue.append(lobby_created.emit.bind(1, NEW_LOBBY_ID))
	# Steam also tells the creator that it entered its own lobby.
	_queue.append(lobby_joined.emit.bind(NEW_LOBBY_ID, 0, false, 1))


func joinLobby(steam_lobby_id: int) -> void:
	calls.append("joinLobby:%d" % steam_lobby_id)
	if lobby_enter_response == 1:
		lobby_owner = FRIEND_ID
		lobby_members = [FRIEND_ID, STEAM_ID]
	_queue.append(lobby_joined.emit.bind(steam_lobby_id, 0, false, lobby_enter_response))


func leaveLobby(steam_lobby_id: int) -> void:
	left_lobbies.append(steam_lobby_id)
	lobby_members = []


func getLobbyOwner(_steam_lobby_id: int) -> int:
	return lobby_owner


func getNumLobbyMembers(_steam_lobby_id: int) -> int:
	return lobby_members.size()


func getLobbyMemberByIndex(_steam_lobby_id: int, member: int) -> int:
	return lobby_members[member]


func setLobbyData(_steam_lobby_id: int, key: String, value: String) -> bool:
	lobby_data[key] = value
	return true


func getLobbyData(_steam_lobby_id: int, key: String) -> String:
	return lobby_data.get(key, "")


func setLobbyType(_steam_lobby_id: int, new_type: int) -> bool:
	lobby_type = new_type
	return true


func setLobbyJoinable(_steam_lobby_id: int, joinable: bool) -> bool:
	lobby_joinable = joinable
	return true


func hasFriend(steam_id: int, _friend_flags: int) -> bool:
	return friends.has(steam_id)


func startVoiceRecording() -> void:
	voice_recording = true


func stopVoiceRecording() -> void:
	voice_recording = false


func getVoice(_buffer_size: int = 1024) -> Dictionary:
	if voice_ready.is_empty():
		return {"result": 3 if voice_recording else 2, "buffer": PackedByteArray(), "size": 0}
	var bytes: PackedByteArray = voice_ready
	voice_ready = PackedByteArray()
	return {"result": 0, "buffer": bytes, "size": bytes.size()}


func getVoiceOptimalSampleRate() -> int:
	return 24000


## The fake codec: every byte becomes one 16 bit sample. Like the real one the answer is
## longer than what it holds.
func decompressVoice(
	voice_data: PackedByteArray, _sample_rate: int = 11025, _buffer_size: int = 20480
) -> Dictionary:
	var samples: Array = []
	for byte: int in voice_data:
		samples.append(0)
		samples.append(byte)
	samples.append_array([9, 9, 9])
	return {"result": 0, "size": voice_data.size() * 2, "uncompressed": samples}


func _all_items() -> Array:
	var result: Array = []
	for def_id: int in items:
		result.append(_item_row(def_id, items[def_id]))
	return result


func _item_row(def_id: int, quantity: int) -> Dictionary:
	return {"item_id": def_id * 10, "item_definition": def_id, "flags": 0, "quantity": quantity}


func _new_result(result_items: Array) -> int:
	var handle: int = _next_handle
	_next_handle += 1
	_results[handle] = result_items
	return handle
