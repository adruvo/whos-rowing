extends GdUnitTestSuite

const FIXTURES: String = "res://test/fixtures/saves/"

var _dir: String
var _path: String


func before_test() -> void:
	_dir = create_temp_dir("save_store")
	_path = _dir.path_join("save.json")
	SaveStore.new(_path).delete_all()


func _store_with(fixture: String) -> SaveStore:
	DirAccess.copy_absolute(FIXTURES + fixture, _path)
	return SaveStore.new(_path)


func _read_json(file_path: String) -> Dictionary:
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file_path))
	return parsed


func test_missing_file_gives_defaults() -> void:
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.NEW)
	assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)


func test_fixture_v1_loads_and_migrates() -> void:
	var store: SaveStore = _store_with("v1.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.MIGRATED)
	assert_int(SaveProfile.best_score(data)).is_equal(42)
	assert_int(SaveProfile.runs(data)).is_equal(1)


func test_fixture_v2_loads_and_migrates() -> void:
	var store: SaveStore = _store_with("v2.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.MIGRATED)
	assert_int(SaveProfile.best_score(data)).is_equal(17)
	assert_int(SaveProfile.runs(data)).is_equal(5)


func test_fixture_v4_is_migrated() -> void:
	var store: SaveStore = _store_with("v4.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.MIGRATED)
	assert_int(SaveProfile.best_score(data)).is_equal(640)
	assert_str(SaveProfile.hat(data)).is_equal("duck")
	var restored: VoyageSim = VoyageSim.from_dict(SaveProfile.voyage(data))
	# What was paid for parts is steps of kits now, and the rest came back in coins: 120 and 75.
	assert_int(restored.coins).is_equal(195)
	assert_int(restored.leg_index).is_equal(1)


func test_fixture_v9_loads_unchanged() -> void:
	var store: SaveStore = _store_with("v9.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.OK)
	var season: Dictionary = SaveProfile.season(data)
	assert_int(Season.seals(season, 0)).is_equal(7)
	assert_int(Season.seals(season, 1)).is_equal(StageDefs.ARRIVED)
	assert_int(Season.total(season)).is_equal(4)
	assert_str(SaveProfile.paint(data)).is_equal("frost")


func test_fixture_v8_keeps_the_kits_it_had() -> void:
	var store: SaveStore = _store_with("v8.json")
	var season: Dictionary = SaveProfile.season(store.load_data())
	assert_int(store.last_status).is_equal(SaveStore.Status.MIGRATED)
	assert_int(Season.total(season)).is_equal(4)
	assert_int(Harbour.kits(season).size()).is_equal(KitDefs.count())
	assert_int(Harbour.bits(season) & Harbour.LETTERS).is_equal(Harbour.LETTERS)
	assert_bool(Harbour.has(season, "water")).is_true()
	assert_bool(Harbour.has(season, "step")).is_false()


func test_fixture_v7_finds_the_stages_of_its_rivers_open() -> void:
	var store: SaveStore = _store_with("v7.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.MIGRATED)
	# Two won voyages: every stage of the first two rivers is open, no seal is given away.
	var season: Dictionary = SaveProfile.season(data)
	assert_int(Season.total(season)).is_equal(0)
	assert_bool(Season.is_open(season, 2)).is_true()
	assert_bool(Season.is_open(season, 3)).is_false()
	assert_str(SaveProfile.boat(data)).is_equal("tub")
	assert_str(SaveProfile.paint(data)).is_equal("frost")
	assert_str(SaveProfile.pennant(data)).is_equal("duck")
	assert_str(SaveProfile.hat(data)).is_equal("earmuffs")
	assert_str(str(SaveProfile.crew_voyage(data)["river"])).is_equal("floes")


func test_fixture_v6_gets_the_classic_paint_and_no_pennant() -> void:
	var store: SaveStore = _store_with("v6.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.MIGRATED)
	assert_int(SaveMigrations.version_of(data)).is_equal(9)
	assert_str(SaveProfile.boat(data)).is_equal("tub")
	assert_int(SaveProfile.daily_best(data, 20437)).is_equal(540)
	assert_str(SaveProfile.paint(data)).is_equal("classic")
	assert_str(SaveProfile.pennant(data)).is_equal("none")
	SaveProfile.set_paint(data, "no such paint")
	assert_str(SaveProfile.paint(data)).is_equal("classic")
	SaveProfile.set_pennant(data, "star")
	assert_str(SaveProfile.pennant(data)).is_equal("star")


func test_fixture_v5_is_migrated() -> void:
	var store: SaveStore = _store_with("v5.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.MIGRATED)
	assert_int(SaveProfile.stats(data)["contracts_done"]).is_equal(3)
	assert_str(SaveProfile.crew_id(data)).is_equal("00112233445566778899aabb")
	var restored: VoyageSim = VoyageSim.from_dict(SaveProfile.crew_voyage(data), 3)
	assert_int(restored.river_index).is_equal(RiverDefs.index_of("murmur"))
	assert_int(restored.leg_index).is_equal(2)
	assert_int(restored.coins).is_equal(260 + 75)
	assert_str(str(SaveProfile.last_crew(data)["address"])).is_equal("127.0.0.1")


func test_fixture_v3_is_migrated() -> void:
	var store: SaveStore = _store_with("v3.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.MIGRATED)
	assert_int(SaveProfile.best_score(data)).is_equal(9)
	assert_int(SaveProfile.pickups(data)).is_equal(21)
	var unlocked: Array = data["unlocked"]
	assert_array(unlocked).contains_exactly(["hat"])


func test_every_version_has_a_fixture() -> void:
	for version: int in range(1, SaveMigrations.CURRENT_VERSION + 1):
		assert_bool(FileAccess.file_exists(FIXTURES + "v%d.json" % version)).is_true()


func test_round_trip() -> void:
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = SaveMigrations.defaults()
	SaveProfile.record_run(data, 12, 12)
	assert_int(store.save_data(data)).is_equal(OK)
	var loaded: Dictionary = SaveStore.new(_path).load_data()
	assert_int(SaveProfile.best_score(loaded)).is_equal(12)
	assert_bool(FileAccess.file_exists(store.temp_path())).is_false()


func test_save_writes_current_version_even_if_data_says_otherwise() -> void:
	var store: SaveStore = SaveStore.new(_path)
	store.save_data({"version": 1, "profile": {"best_score": 3}})
	assert_int(SaveMigrations.version_of(_read_json(_path))).is_equal(
		SaveMigrations.CURRENT_VERSION
	)


func test_second_save_keeps_previous_as_backup() -> void:
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = SaveMigrations.defaults()
	SaveProfile.record_run(data, 1, 1)
	store.save_data(data)
	assert_bool(FileAccess.file_exists(store.backup_path())).is_false()
	SaveProfile.record_run(data, 2, 2)
	store.save_data(data)
	assert_int(SaveProfile.best_score(_read_json(store.backup_path()))).is_equal(1)
	assert_int(SaveProfile.best_score(store.load_data())).is_equal(2)


func test_corrupt_main_recovers_from_backup() -> void:
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = SaveMigrations.defaults()
	SaveProfile.record_run(data, 7, 7)
	store.save_data(data)
	SaveProfile.record_run(data, 8, 8)
	store.save_data(data)
	DirAccess.copy_absolute(FIXTURES + "corrupt.json", _path)
	var loaded: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RECOVERED_FROM_BACKUP)
	assert_int(SaveProfile.best_score(loaded)).is_equal(7)
	assert_bool(FileAccess.file_exists(store.corrupt_path())).is_true()
	assert_bool(FileAccess.file_exists(_path)).is_false()


func test_corrupt_main_without_backup_resets() -> void:
	var store: SaveStore = _store_with("corrupt.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RESET_CORRUPT)
	assert_int(SaveProfile.best_score(data)).is_equal(0)
	assert_bool(FileAccess.file_exists(store.corrupt_path())).is_true()


func test_non_object_json_counts_as_corrupt() -> void:
	var store: SaveStore = _store_with("not_object.json")
	store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RESET_CORRUPT)


func test_empty_file_counts_as_corrupt() -> void:
	FileAccess.open(_path, FileAccess.WRITE).close()
	var store: SaveStore = SaveStore.new(_path)
	store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RESET_CORRUPT)


func test_missing_main_uses_backup() -> void:
	DirAccess.copy_absolute(FIXTURES + "v3.json", _path + ".bak")
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RECOVERED_FROM_BACKUP)
	assert_int(SaveProfile.best_score(data)).is_equal(9)


func test_newer_version_is_set_aside_not_destroyed() -> void:
	var store: SaveStore = _store_with("newer.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RESET_NEWER_VERSION)
	assert_int(SaveProfile.best_score(data)).is_equal(0)
	assert_int(SaveMigrations.version_of(_read_json(store.newer_path()))).is_equal(99)


func test_save_creates_missing_directory() -> void:
	var nested: SaveStore = SaveStore.new(_dir.path_join("deep/er/save.json"))
	assert_int(nested.save_data(SaveMigrations.defaults())).is_equal(OK)
	assert_bool(FileAccess.file_exists(nested.path)).is_true()
	nested.delete_all()


func test_delete_all_removes_every_file() -> void:
	var store: SaveStore = SaveStore.new(_path)
	store.save_data(SaveMigrations.defaults())
	store.save_data(SaveMigrations.defaults())
	store.delete_all()
	assert_bool(FileAccess.file_exists(_path)).is_false()
	assert_bool(FileAccess.file_exists(store.backup_path())).is_false()
