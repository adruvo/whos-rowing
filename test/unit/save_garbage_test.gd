extends GdUnitTestSuite
## Saves come from disks that fill up, cloud syncs that cut files and people who edit them.
## Whatever the bytes, loading must not crash and every reader must give a usable value.

const ROUNDS: int = 120

var _path: String


func before_test() -> void:
	_path = create_temp_dir("save_garbage").path_join("save.json")
	SaveStore.new(_path).delete_all()


func _write(bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


## Every reader of the profile on loaded data; a crash or a wrong type fails the test.
func _read_everything(data: Dictionary) -> void:
	assert_int(SaveProfile.best_score(data)).is_greater_equal(0)
	assert_int(SaveProfile.runs(data)).is_greater_equal(0)
	SaveProfile.stats(data)
	SaveProfile.counts(data)
	assert_str(SaveProfile.boat(data)).is_not_empty()
	SaveProfile.difficulty(data)
	SaveProfile.daily_best(data, 100)
	assert_str(SaveProfile.hat(data)).is_not_empty()
	assert_str(SaveProfile.paint(data)).is_not_empty()
	SaveProfile.pennant(data)
	var voyage: Dictionary = SaveProfile.voyage(data)
	VoyageSim.can_resume(voyage, true)
	VoyageSim.can_resume(SaveProfile.crew_voyage(data), false)
	SaveProfile.last_crew(data)
	AchievementDefs.unlocked(SaveProfile.stats(data))
	SaveProfile.record_run(data, 5, 1)
	SaveProfile.add_stats(data, {"legs": 1})


func test_random_bytes_never_crash() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for round_index: int in ROUNDS:
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(rng.randi_range(0, 400))
		for index: int in bytes.size():
			bytes[index] = rng.randi_range(0, 255)
		_write(bytes)
		var store: SaveStore = SaveStore.new(_path)
		_read_everything(store.load_data())
		store.delete_all()


## A cut file: the start of a real save, as when the power goes during a write.
func test_cut_saves_never_crash() -> void:
	var text: String = JSON.stringify(SaveMigrations.defaults())
	for length: int in range(0, text.length(), 7):
		_write(text.substr(0, length).to_utf8_buffer())
		var store: SaveStore = SaveStore.new(_path)
		_read_everything(store.load_data())
		store.delete_all()


## Valid JSON of the wrong shape: every known key with values of every other type.
func test_wrong_types_in_every_key_never_crash() -> void:
	var odd: Array = [null, -1, 1e300, "x", [], {}, [1, "a", null], {"a": [1]}, true, -9e18]
	var keys: Array = SaveMigrations.defaults().keys()
	for value: Variant in odd:
		var data: Dictionary = SaveMigrations.defaults()
		for key: Variant in keys:
			data[key] = value
		_write(JSON.stringify(data).to_utf8_buffer())
		var store: SaveStore = SaveStore.new(_path)
		_read_everything(store.load_data())
		store.delete_all()


## Nested garbage one level down: the saved voyage and the stats.
func test_garbage_inside_the_voyage_and_stats_never_crashes() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var pool: Array = [null, -3, 7, 2.5, "river", [], {}, [-1, 99999], {"leg": "x"}, false]
	for round_index: int in ROUNDS:
		var data: Dictionary = SaveMigrations.defaults()
		for key: Variant in data.keys():
			var inner: Variant = data[key]
			if inner is Dictionary:
				var nested: Dictionary = inner
				for name: String in [
					"leg", "river", "seed", "hull", "cargo", "coins", "day", "legs"
				]:
					nested[name] = pool[rng.randi_range(0, pool.size() - 1)]
		_write(JSON.stringify(data).to_utf8_buffer())
		var store: SaveStore = SaveStore.new(_path)
		_read_everything(store.load_data())
		store.delete_all()
