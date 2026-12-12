extends GdUnitTestSuite

const BOARD: String = "daily_seed"

var _path: String
var _submitted: Array = []
var _received: Array[LeaderboardEntry] = []
var _purchases: Array = []
var _store_items: Array[StoreItem] = []
var _inventory_changes: int = 0


func before_test() -> void:
	_path = create_temp_dir("null_backend").path_join("platform.json")
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	_submitted = []
	_received = []
	_purchases = []
	_store_items = []
	_inventory_changes = 0


func _backend(path: String = "") -> NullBackend:
	var backend: NullBackend = NullBackend.new(path)
	backend.initialize()
	backend.score_submitted.connect(_on_submitted)
	backend.leaderboard_received.connect(_on_received)
	backend.purchase_finished.connect(_on_purchase)
	backend.store_items_received.connect(_on_store_items)
	backend.inventory_changed.connect(_on_inventory_changed)
	return backend


func _on_submitted(board: String, success: bool, rank: int) -> void:
	_submitted.append([board, success, rank])


func _on_received(_board: String, entries: Array[LeaderboardEntry], _success: bool) -> void:
	_received = entries


func _on_purchase(item_def_id: int, success: bool) -> void:
	_purchases.append([item_def_id, success])


func _on_store_items(items: Array[StoreItem]) -> void:
	_store_items = items


func _on_inventory_changed() -> void:
	_inventory_changes += 1


func _catalog() -> Array[StoreItem]:
	return [StoreItem.create(100, "Pack", "Three skins", "4.99 EUR")]


func test_base_interface_is_inert() -> void:
	var base: PlatformBackend = PlatformBackend.new()
	assert_bool(base.initialize()).is_false()
	assert_str(base.backend_name()).is_equal("base")
	assert_bool(base.unlock_achievement("A")).is_false()
	assert_bool(base.is_achievement_unlocked("A")).is_false()
	assert_int(base.add_stat_int("s", 3)).is_equal(3)
	assert_float(base.get_stat_float("s")).is_equal(0.0)
	assert_bool(base.set_stat_float("s", 1.0)).is_false()
	assert_bool(base.store_stats()).is_false()
	assert_bool(base.owns_dlc(1)).is_false()
	assert_bool(base.has_store()).is_false()
	assert_dict(base.owned_items()).is_empty()
	assert_str(base.player_id() + base.player_name()).is_equal("")
	base.tick()
	base.submit_score(BOARD, 1)
	base.fetch_top(BOARD)
	base.fetch_around_player(BOARD)
	base.list_store_items()
	base.start_purchase(1)
	base.refresh_inventory()
	base.shutdown()


func test_identity() -> void:
	var backend: NullBackend = _backend()
	assert_str(backend.backend_name()).is_equal("null")
	assert_str(backend.player_id()).is_equal(NullBackend.LOCAL_PLAYER_ID)
	assert_str(backend.player_name()).is_equal("Player")


func test_achievements() -> void:
	var backend: NullBackend = _backend()
	assert_bool(backend.is_achievement_unlocked("ACH")).is_false()
	assert_bool(backend.unlock_achievement("ACH")).is_true()
	assert_bool(backend.is_achievement_unlocked("ACH")).is_true()


func test_stats() -> void:
	var backend: NullBackend = _backend()
	assert_int(backend.get_stat_int("runs")).is_equal(0)
	backend.set_stat_int("runs", 4)
	assert_int(backend.add_stat_int("runs", 2)).is_equal(6)
	backend.set_stat_float("time", 1.5)
	assert_float(backend.get_stat_float("time")).is_equal(1.5)
	assert_bool(backend.store_stats()).is_true()


func test_dlc_is_not_owned_unless_set() -> void:
	var backend: NullBackend = _backend()
	assert_bool(backend.owns_dlc(123)).is_false()
	backend.set_dlc_owned(123, true)
	assert_bool(backend.owns_dlc(123)).is_true()


func test_submit_score_reports_rank() -> void:
	var backend: NullBackend = _backend()
	backend.add_local_score(BOARD, "r1", "Rival", 50)
	backend.submit_score(BOARD, 30, PackedInt32Array([7]))
	assert_array(_submitted).is_equal([[BOARD, true, 2]])
	backend.submit_score(BOARD, 80)
	var second: Array = _submitted[1]
	assert_array(second).is_equal([BOARD, true, 1])


func test_keep_best_and_overwrite() -> void:
	var backend: NullBackend = _backend()
	backend.submit_score(BOARD, 40)
	backend.submit_score(BOARD, 10)
	backend.fetch_top(BOARD)
	assert_int(_received[0].score).is_equal(40)
	backend.submit_score(BOARD, 10, PackedInt32Array(), false)
	backend.fetch_top(BOARD)
	assert_int(_received[0].score).is_equal(10)
	assert_int(_received.size()).is_equal(1)


func test_fetch_top_is_sorted_and_limited() -> void:
	var backend: NullBackend = _backend()
	for index: int in 15:
		backend.add_local_score(BOARD, "r%d" % index, "Rival %d" % index, index * 10)
	backend.fetch_top(BOARD, 5)
	assert_int(_received.size()).is_equal(5)
	assert_int(_received[0].score).is_equal(140)
	assert_int(_received[0].rank).is_equal(1)
	assert_int(_received[4].rank).is_equal(5)
	assert_bool(_received[0].is_local_player).is_false()
	assert_str(_received[0].player_name).is_equal("Rival 14")


func test_fetch_around_player() -> void:
	var backend: NullBackend = _backend()
	for index: int in 20:
		backend.add_local_score(BOARD, "r%d" % index, "Rival", (index + 1) * 10)
	backend.submit_score(BOARD, 105, PackedInt32Array([3, 4]))
	backend.fetch_around_player(BOARD, 2, 2)
	assert_int(_received.size()).is_equal(5)
	assert_int(_received[2].score).is_equal(105)
	assert_bool(_received[2].is_local_player).is_true()
	assert_array(Array(_received[2].details)).is_equal([3, 4])
	assert_int(_received[0].rank).is_equal(_received[2].rank - 2)


func test_fetch_around_player_without_score_gives_top() -> void:
	var backend: NullBackend = _backend()
	backend.add_local_score(BOARD, "r1", "Rival", 5)
	backend.fetch_around_player(BOARD, 2, 2)
	assert_int(_received.size()).is_equal(1)
	backend.fetch_top("unknown_board")
	assert_int(_received.size()).is_equal(0)


func test_board_size_is_capped() -> void:
	var backend: NullBackend = _backend()
	for index: int in NullBackend.MAX_ROWS_PER_BOARD + 20:
		backend.add_local_score(BOARD, "r%d" % index, "Rival", index)
	backend.fetch_top(BOARD, 1000)
	assert_int(_received.size()).is_equal(NullBackend.MAX_ROWS_PER_BOARD)


func test_store_lists_catalog() -> void:
	var backend: NullBackend = _backend()
	assert_bool(backend.has_store()).is_false()
	backend.set_store_catalog(_catalog())
	assert_bool(backend.has_store()).is_true()
	backend.list_store_items()
	assert_int(_store_items.size()).is_equal(1)
	assert_str(_store_items[0].title).is_equal("Pack")
	assert_str(_store_items[0].price_text).is_equal("4.99 EUR")
	assert_str(_store_items[0].description).is_equal("Three skins")


func test_purchase_grants_item_when_simulated() -> void:
	var backend: NullBackend = _backend()
	backend.set_store_catalog(_catalog())
	backend.simulate_purchases = true
	backend.start_purchase(100)
	assert_array(_purchases).is_equal([[100, true]])
	assert_int(backend.owned_items()[100]).is_equal(1)
	assert_int(_inventory_changes).is_equal(1)


func test_purchase_fails_when_not_simulated_or_unknown() -> void:
	var backend: NullBackend = _backend()
	backend.set_store_catalog(_catalog())
	backend.simulate_purchases = false
	backend.start_purchase(100)
	backend.simulate_purchases = true
	backend.start_purchase(555)
	assert_array(_purchases).is_equal([[100, false], [555, false]])
	assert_dict(backend.owned_items()).is_empty()


func test_grant_and_refresh() -> void:
	var backend: NullBackend = _backend()
	backend.grant_item(7, 2)
	backend.grant_item(7)
	assert_int(backend.owned_items()[7]).is_equal(3)
	backend.refresh_inventory()
	assert_int(_inventory_changes).is_equal(3)


func test_everything_persists_to_json() -> void:
	var backend: NullBackend = _backend(_path)
	backend.local_player_name = "Ada"
	backend.unlock_achievement("ACH")
	backend.set_stat_int("runs", 9)
	backend.set_stat_float("time", 2.5)
	backend.add_local_score(BOARD, "r1", "Rival", 50)
	backend.submit_score(BOARD, 70, PackedInt32Array([1, 2]))
	backend.grant_item(100, 2)
	backend.shutdown()

	var again: NullBackend = _backend(_path)
	assert_str(again.player_name()).is_equal("Ada")
	assert_bool(again.is_achievement_unlocked("ACH")).is_true()
	assert_int(again.get_stat_int("runs")).is_equal(9)
	assert_float(again.get_stat_float("time")).is_equal(2.5)
	assert_int(again.owned_items()[100]).is_equal(2)
	again.fetch_top(BOARD)
	assert_int(_received.size()).is_equal(2)
	assert_int(_received[0].score).is_equal(70)
	assert_bool(_received[0].is_local_player).is_true()
	assert_array(Array(_received[0].details)).is_equal([1, 2])


func test_broken_storage_file_is_ignored() -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("][ not json")
	file.close()
	var backend: NullBackend = _backend(_path)
	assert_int(backend.get_stat_int("runs")).is_equal(0)
	file = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string('{"boards": {"daily_seed": "wrong"}, "stats": 5, "inventory": []}')
	file.close()
	var second: NullBackend = _backend(_path)
	second.fetch_top(BOARD)
	assert_int(_received.size()).is_equal(0)


func test_store_page_and_rich_presence_are_local() -> void:
	var backend: NullBackend = _backend()
	assert_bool(backend.open_store_page()).is_false()
	assert_bool(backend.set_rich_presence("status", "Menu")).is_true()
	assert_str(backend.rich_presence()["status"]).is_equal("Menu")
	backend.clear_rich_presence()
	assert_dict(backend.rich_presence()).is_empty()
	var base: PlatformBackend = PlatformBackend.new()
	assert_bool(base.open_store_page()).is_false()
	assert_bool(base.set_rich_presence("a", "b")).is_false()
	base.clear_rich_presence()
