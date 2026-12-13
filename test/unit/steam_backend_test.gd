extends GdUnitTestSuite

const BOARD: String = "daily_seed"
## Any own app. On the test app 480 all writes are blocked.
const APP: int = 2000000

var _steam: FakeSteam
var _submitted: Array = []
var _received_boards: Array[String] = []
var _received_success: Array[bool] = []
var _received_entries: Array[LeaderboardEntry] = []
var _purchases: Array = []
var _store_items: Array[StoreItem] = []


func before_test() -> void:
	_steam = FakeSteam.new()
	_submitted = []
	_received_boards = []
	_received_success = []
	_received_entries = []
	_purchases = []
	_store_items = []


func _backend() -> SteamBackend:
	var backend: SteamBackend = SteamBackend.new(_steam, APP)
	backend.score_submitted.connect(_on_submitted)
	backend.leaderboard_received.connect(_on_received)
	backend.purchase_finished.connect(_on_purchase)
	backend.store_items_received.connect(_on_store_items)
	return backend


## Runs Steam callbacks until every queued answer (and its follow-up) is delivered.
func _pump(backend: SteamBackend, rounds: int = 6) -> void:
	for index: int in rounds:
		backend.tick()


func _ready_backend() -> SteamBackend:
	var backend: SteamBackend = _backend()
	backend.initialize()
	_pump(backend)
	return backend


func _on_submitted(board: String, success: bool, rank: int) -> void:
	_submitted.append([board, success, rank])


func _on_received(board: String, entries: Array[LeaderboardEntry], success: bool) -> void:
	_received_boards.append(board)
	_received_success.append(success)
	_received_entries = entries


func _on_purchase(item_def_id: int, success: bool) -> void:
	_purchases.append([item_def_id, success])


func _on_store_items(items: Array[StoreItem]) -> void:
	_store_items = items


func test_initialize_succeeds_and_loads_inventory() -> void:
	_steam.items = {100: 2}
	var backend: SteamBackend = _backend()
	assert_bool(backend.initialize()).is_true()
	assert_dict(backend.owned_items()).is_empty()
	_pump(backend)
	assert_str(backend.backend_name()).is_equal("steam")
	assert_str(backend.player_id()).is_equal(str(FakeSteam.STEAM_ID))
	assert_str(backend.player_name()).is_equal("Fake Player")
	assert_bool(_steam.calls.has("loadItemDefinitions")).is_true()
	assert_int(backend.owned_items()[100]).is_equal(2)
	assert_bool(backend.has_store()).is_true()
	assert_int(_steam.destroyed.size()).is_equal(1)
	assert_int(_steam.leaderboard_details_max).is_equal(SteamBackend.DETAILS_MAX)


func test_init_app_id_is_left_to_steam_when_steam_started_the_game() -> void:
	assert_int(SteamBackend.init_app_id(480, "")).is_equal(480)
	assert_int(SteamBackend.init_app_id(480, "2000000")).is_equal(0)
	assert_int(SteamBackend.init_app_id(480, "junk")).is_equal(480)
	assert_int(SteamBackend.init_app_id(480)).is_between(0, 480)


func test_initialize_fails_when_steam_is_not_running() -> void:
	_steam.init_status = 2
	var backend: SteamBackend = _backend()
	assert_bool(backend.initialize()).is_false()
	assert_bool(backend.has_store()).is_false()
	assert_bool(SteamBackend.new(null, 480).initialize()).is_false()


func test_calls_before_init_are_safe() -> void:
	var backend: SteamBackend = _backend()
	assert_bool(backend.unlock_achievement("A")).is_false()
	assert_bool(backend.is_achievement_unlocked("A")).is_false()
	assert_bool(backend.set_stat_int("s", 1)).is_false()
	assert_bool(backend.set_stat_float("s", 1.0)).is_false()
	assert_int(backend.get_stat_int("s")).is_equal(0)
	assert_float(backend.get_stat_float("s")).is_equal(0.0)
	assert_bool(backend.store_stats()).is_false()
	assert_bool(backend.owns_dlc(5)).is_false()
	assert_str(backend.player_name()).is_equal("")
	backend.tick()
	backend.refresh_inventory()
	backend.shutdown()
	backend.submit_score(BOARD, 5)
	backend.fetch_top(BOARD)
	backend.start_purchase(100)
	backend.list_store_items()
	assert_bool(backend.clear_achievement("A")).is_false()
	assert_bool(backend.open_store_page()).is_false()
	assert_bool(backend.set_rich_presence("status", "x")).is_false()
	backend.clear_rich_presence()
	assert_bool(backend.lobby().is_available()).is_false()
	assert_array(_submitted).is_equal([[BOARD, false, 0]])
	assert_array(_received_success).is_equal([false])
	assert_array(_purchases).is_equal([[100, false]])
	assert_int(_steam.callbacks_run).is_equal(0)


func test_achievements_and_stats() -> void:
	var backend: SteamBackend = _ready_backend()
	assert_bool(backend.unlock_achievement("ACH")).is_true()
	assert_bool(backend.is_achievement_unlocked("ACH")).is_true()
	assert_bool(backend.is_achievement_unlocked("OTHER")).is_false()
	backend.set_stat_int("runs", 3)
	assert_int(backend.add_stat_int("runs", 2)).is_equal(5)
	backend.set_stat_float("time", 0.5)
	assert_float(backend.get_stat_float("time")).is_equal(0.5)
	assert_bool(backend.store_stats()).is_true()
	assert_bool(backend.clear_achievement("ACH")).is_true()
	assert_bool(backend.is_achievement_unlocked("ACH")).is_false()
	backend.shutdown()
	backend.shutdown()
	assert_int(_steam.calls.count("storeStats")).is_equal(2)
	assert_bool(_steam.shut_down).is_true()
	assert_int(_steam.calls.count("steamShutdown")).is_equal(1)


func test_tick_runs_callbacks() -> void:
	var backend: SteamBackend = _ready_backend()
	var before: int = _steam.callbacks_run
	backend.tick()
	backend.tick()
	assert_int(_steam.callbacks_run).is_equal(before + 2)


func test_dlc_ownership() -> void:
	_steam.dlc = [777]
	var backend: SteamBackend = _ready_backend()
	assert_bool(backend.owns_dlc(777)).is_true()
	assert_bool(backend.owns_dlc(778)).is_false()
	assert_bool(backend.owns_dlc(0)).is_false()


func test_submit_score_finds_board_once() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.submit_score(BOARD, 120, PackedInt32Array([1]))
	backend.submit_score(BOARD, 150)
	_pump(backend)
	assert_array(_submitted).is_equal([[BOARD, true, 1], [BOARD, true, 1]])
	assert_int(_steam.calls.count("findLeaderboard:" + BOARD)).is_equal(1)
	assert_bool(_steam.calls.has("upload:150:true")).is_true()


func test_unknown_board_fails_cleanly_and_queue_continues() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.submit_score("missing", 5)
	backend.fetch_top("missing")
	backend.submit_score(BOARD, 9)
	_pump(backend)
	assert_array(_submitted).is_equal([["missing", false, 0], [BOARD, true, 1]])
	assert_array(_received_success).is_equal([false])


func test_fetch_top_and_around_player() -> void:
	_steam.rows = [
		{"score": 300, "steam_id": 42, "global_rank": 1, "details": PackedInt32Array([9])},
		{"score": 200, "steam_id": FakeSteam.STEAM_ID, "global_rank": 2},
	]
	var backend: SteamBackend = _ready_backend()
	backend.fetch_top(BOARD, 10)
	backend.fetch_around_player(BOARD, 3, 4)
	_pump(backend)
	assert_bool(_steam.calls.has("download:1:10:0")).is_true()
	assert_bool(_steam.calls.has("download:-3:4:1")).is_true()
	assert_array(_received_success).is_equal([true, true])
	assert_int(_received_entries.size()).is_equal(2)
	assert_str(_received_entries[0].player_name).is_equal("Rival 42")
	assert_int(_received_entries[0].score).is_equal(300)
	assert_array(Array(_received_entries[0].details)).is_equal([9])
	assert_bool(_received_entries[0].is_local_player).is_false()
	assert_bool(_received_entries[1].is_local_player).is_true()
	assert_int(_received_entries[1].rank).is_equal(2)


func test_store_items_have_names_and_prices() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.list_store_items()
	_pump(backend)
	assert_int(_store_items.size()).is_equal(2)
	assert_int(_store_items[0].def_id).is_equal(100)
	assert_str(_store_items[0].title).is_equal("name of 100")
	assert_str(_store_items[0].price_text).is_equal("4.99 EUR")


func test_purchase_success_updates_inventory() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.start_purchase(100)
	_pump(backend)
	assert_array(_purchases).is_equal([[100, true]])
	assert_int(backend.owned_items()[100]).is_equal(1)
	assert_bool(_steam.calls.has("startPurchase:100")).is_true()


func test_purchase_that_cannot_start_fails() -> void:
	_steam.purchase_starts = false
	var backend: SteamBackend = _ready_backend()
	backend.start_purchase(100)
	_pump(backend)
	assert_array(_purchases).is_equal([[100, false]])
	assert_dict(backend.owned_items()).is_empty()


func test_abandoned_checkout_stays_pending_until_item_arrives() -> void:
	_steam.purchase_completes = false
	var backend: SteamBackend = _ready_backend()
	backend.start_purchase(100)
	_pump(backend)
	assert_array(_purchases).is_empty()
	_steam.items = {100: 1}
	backend.refresh_inventory()
	_pump(backend)
	assert_array(_purchases).is_equal([[100, true]])


func test_failed_inventory_result_is_destroyed_and_ignored() -> void:
	var backend: SteamBackend = _ready_backend()
	_steam.items = {5: 1}
	_steam.inventory_result_ready.emit(2, 99)
	assert_bool(_steam.destroyed.has(99)).is_true()
	assert_bool(backend.owned_items().has(5)).is_false()


func test_full_update_signal_does_not_wipe_the_inventory() -> void:
	# Steam sends inventory_full_update and inventory_result_ready for one getAllItems.
	# Reading the handle twice gave an empty inventory before; only the result is read now.
	_steam.items = {100: 3}
	var backend: SteamBackend = _ready_backend()
	backend.refresh_inventory()
	_pump(backend)
	assert_int(backend.owned_items()[100]).is_equal(3)
	assert_int(_steam.destroyed.size()).is_equal(2)


func test_foreign_inventory_result_triggers_a_full_refresh() -> void:
	_steam.items = {100: 1}
	var backend: SteamBackend = _ready_backend()
	_steam.items = {100: 1, 7: 2}
	var before: int = _steam.calls.count("getAllItems")
	_steam.inventory_result_ready.emit(1, 500)
	assert_bool(_steam.destroyed.has(500)).is_true()
	assert_int(_steam.calls.count("getAllItems")).is_equal(before + 1)
	_pump(backend)
	assert_int(backend.owned_items()[7]).is_equal(2)


func test_keep_best_false_is_passed_on() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.submit_score(BOARD, 7, PackedInt32Array(), false)
	_pump(backend)
	assert_bool(_steam.calls.has("upload:7:false")).is_true()


func test_price_request_failure_gives_no_items() -> void:
	_steam.prices_result = 2
	var backend: SteamBackend = _ready_backend()
	backend.list_store_items()
	_pump(backend)
	assert_int(_store_items.size()).is_equal(0)


func test_store_page_uses_overlay_or_browser() -> void:
	var opened: Array[String] = []
	var backend: SteamBackend = _ready_backend()
	backend.open_url = func(url: String) -> void: opened.append(url)
	assert_bool(backend.open_store_page()).is_true()
	assert_array(opened).is_equal(["https://store.steampowered.com/app/2000000"])
	_steam.overlay_enabled = true
	assert_bool(backend.open_store_page(1234)).is_true()
	assert_bool(_steam.calls.has("overlayStore:1234:0")).is_true()
	assert_int(opened.size()).is_equal(1)


func test_rich_presence() -> void:
	var backend: SteamBackend = _ready_backend()
	assert_bool(backend.set_rich_presence("status", "In a run")).is_true()
	assert_str(_steam.rich_presence["status"]).is_equal("In a run")
	backend.clear_rich_presence()
	assert_dict(_steam.rich_presence).is_empty()


func test_lobby_is_a_steam_lobby_and_is_left_on_shutdown() -> void:
	var backend: SteamBackend = _ready_backend()
	var lobby: PlatformLobby = backend.lobby()
	assert_object(lobby).is_instanceof(SteamLobby)
	lobby.create(2)
	_pump(backend)
	assert_bool(lobby.is_in_lobby()).is_true()
	backend.shutdown()
	assert_array(_steam.left_lobbies).is_equal([FakeSteam.NEW_LOBBY_ID])


func test_nothing_is_ever_written_on_the_test_app() -> void:
	assert_bool(SteamBackend.may_write(480, "")).is_false()
	assert_bool(SteamBackend.may_write(480, "2000000")).is_false()
	assert_bool(SteamBackend.may_write(2000000, "480")).is_false()
	assert_bool(SteamBackend.may_write(2000000, "")).is_true()
	assert_bool(SteamBackend.may_write(2000000, "2000000")).is_true()
	var backend: SteamBackend = SteamBackend.new(_steam, SteamBackend.TEST_APP_ID)
	backend.score_submitted.connect(_on_submitted)
	assert_bool(backend.initialize()).is_true()
	_steam.calls.clear()
	assert_bool(backend.unlock_achievement("A")).is_false()
	assert_bool(backend.clear_achievement("A")).is_false()
	assert_bool(backend.set_stat_int("s", 3)).is_false()
	assert_bool(backend.set_stat_float("f", 3.0)).is_false()
	assert_bool(backend.store_stats()).is_false()
	backend.submit_score(BOARD, 100)
	_pump(backend)
	assert_int(_submitted.size()).is_equal(1)
	assert_bool(_steam.achievements.is_empty()).is_true()
	assert_bool(_steam.stats.is_empty()).is_true()
	assert_array(Array(_steam.calls)).is_empty()
	backend.shutdown()


func test_voice_comes_from_the_backend() -> void:
	assert_bool(PlatformBackend.new().voice().is_available()).is_false()
	var backend: SteamBackend = _ready_backend()
	assert_bool(backend.voice().is_available()).is_true()
	backend.voice().start()
	backend.shutdown()
	assert_bool(_steam.voice_recording).is_false()
