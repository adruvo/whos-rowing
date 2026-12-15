extends GdUnitTestSuite


func test_defaults_are_current_version() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)
	assert_bool(SaveMigrations.can_migrate(data)).is_true()
	assert_int(SaveProfile.best_score(data)).is_equal(0)


func test_version_of_handles_json_numbers_and_garbage() -> void:
	assert_int(SaveMigrations.version_of({"version": 2.0})).is_equal(2)
	assert_int(SaveMigrations.version_of({"version": 2})).is_equal(2)
	assert_int(SaveMigrations.version_of({"version": 2.5})).is_equal(0)
	assert_int(SaveMigrations.version_of({"version": "3"})).is_equal(0)
	assert_int(SaveMigrations.version_of({})).is_equal(0)


func test_v1_migrates_through_every_step() -> void:
	var data: Dictionary = SaveMigrations.migrate({"version": 1.0, "score": 42.0})
	assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)
	assert_int(SaveProfile.best_score(data)).is_equal(42)
	assert_int(SaveProfile.runs(data)).is_equal(1)
	assert_int(SaveProfile.pickups(data)).is_equal(0)
	assert_bool(data.has("score")).is_false()
	assert_bool(data.has("unlocked")).is_true()


func test_v1_with_zero_score_has_no_runs() -> void:
	var data: Dictionary = SaveMigrations.migrate({"version": 1, "score": 0})
	assert_int(SaveProfile.runs(data)).is_equal(0)


func test_v2_migrates() -> void:
	var data: Dictionary = SaveMigrations.migrate({"version": 2, "best_score": 17, "runs": 5})
	assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)
	assert_int(SaveProfile.best_score(data)).is_equal(17)
	assert_int(SaveProfile.runs(data)).is_equal(5)


func test_current_version_is_kept_and_missing_keys_filled() -> void:
	var source: Dictionary = {"version": 3, "profile": {"best_score": 9}, "extra": "kept"}
	var data: Dictionary = SaveMigrations.migrate(source)
	assert_int(SaveProfile.best_score(data)).is_equal(9)
	assert_int(SaveProfile.runs(data)).is_equal(0)
	assert_str(str(data["extra"])).is_equal("kept")
	assert_bool(data.has("daily")).is_true()
	assert_bool(source.has("daily")).is_false()


func test_unknown_versions_are_rejected() -> void:
	assert_dict(SaveMigrations.migrate({"version": 99})).is_empty()
	assert_dict(SaveMigrations.migrate({"version": 0})).is_empty()
	assert_dict(SaveMigrations.migrate({"score": 5})).is_empty()
	assert_bool(SaveMigrations.can_migrate({"version": 99})).is_false()


func test_wrong_value_types_do_not_crash() -> void:
	var data: Dictionary = SaveMigrations.migrate({"version": 1, "score": "many"})
	assert_int(SaveProfile.best_score(data)).is_equal(0)


func test_profile_record_run() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	assert_bool(SaveProfile.record_run(data, 5, 5)).is_true()
	assert_bool(SaveProfile.record_run(data, 3, 3)).is_false()
	assert_bool(SaveProfile.record_run(data, 5, -2)).is_false()
	assert_int(SaveProfile.best_score(data)).is_equal(5)
	assert_int(SaveProfile.runs(data)).is_equal(3)
	assert_int(SaveProfile.pickups(data)).is_equal(8)


func test_profile_reads_from_broken_data() -> void:
	assert_int(SaveProfile.best_score({})).is_equal(0)
	assert_int(SaveProfile.best_score({"profile": "nope"})).is_equal(0)
	assert_int(SaveProfile.runs({"profile": {"runs": "x"}})).is_equal(0)
	var data: Dictionary = {}
	SaveProfile.record_run(data, 2, 2)
	assert_int(SaveProfile.best_score(data)).is_equal(2)


func test_v3_migrates_pickups_to_delivered_crates() -> void:
	var source: Dictionary = {"version": 3, "profile": {"best_score": 9, "pickups": 21}}
	var data: Dictionary = SaveMigrations.migrate(source)
	assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)
	var stats: Dictionary = SaveProfile.stats(data)
	assert_int(stats["crates_delivered"]).is_equal(21)
	assert_int(stats["swims"]).is_equal(0)
	assert_str(SaveProfile.hat(data)).is_equal("captain")
	assert_bool(SaveProfile.voyage(data).is_empty()).is_true()


func test_profile_records_a_voyage_and_keeps_the_hat() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	assert_bool(SaveProfile.record_voyage(data, 300, 12, 2, 40, true)).is_true()
	assert_bool(SaveProfile.record_voyage(data, 100, 3, 1, 5, false)).is_false()
	var stats: Dictionary = SaveProfile.stats(data)
	assert_int(stats["crates_delivered"]).is_equal(15)
	assert_int(stats["swims"]).is_equal(3)
	assert_int(stats["synced_strokes"]).is_equal(45)
	assert_int(stats["voyages_won"]).is_equal(1)
	assert_int(SaveProfile.best_score(data)).is_equal(300)
	SaveProfile.set_hat(data, "duck")
	assert_str(SaveProfile.hat(data)).is_equal("duck")
	SaveProfile.set_hat(data, "no such hat")
	assert_str(SaveProfile.hat(data)).is_equal("captain")
	data["profile"] = {"hat": 5}
	assert_str(SaveProfile.hat(data)).is_equal("captain")


func test_saved_voyage_round_trips_through_the_profile() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	var voyage: VoyageSim = VoyageSim.new(0, 1, 99)
	voyage.coins = 140
	SaveProfile.set_voyage(data, voyage.to_dict())
	var text: String = JSON.stringify(data)
	var parsed: Dictionary = JSON.parse_string(text)
	var restored: VoyageSim = VoyageSim.from_dict(
		SaveProfile.voyage(SaveMigrations.migrate(parsed))
	)
	assert_object(restored).is_not_null()
	assert_int(restored.coins).is_equal(140)
	assert_int(restored.seed_value).is_equal(99)
	data["voyage"] = "broken"
	assert_bool(SaveProfile.voyage(data).is_empty()).is_true()


func test_v4_river_numbers_become_ids() -> void:
	for river: int in 3:
		var source: Dictionary = {"version": 4, "voyage": {"river": float(river), "seed": 5}}
		var data: Dictionary = SaveMigrations.migrate(source)
		assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)
		assert_str(str(SaveProfile.voyage(data)["river"])).is_equal(SaveMigrations.V4_RIVERS[river])
		assert_bool(RiverDefs.IDS.has(SaveMigrations.V4_RIVERS[river])).is_true()
	var broken: Dictionary = SaveMigrations.migrate({"version": 4, "voyage": {"river": "x"}})
	assert_str(str(SaveProfile.voyage(broken)["river"])).is_equal("mellow")
	var none: Dictionary = SaveMigrations.migrate({"version": 4, "voyage": {}})
	assert_bool(SaveProfile.voyage(none).is_empty()).is_true()
	assert_bool(SaveProfile.crew_voyage(none).is_empty()).is_true()
	assert_bool(SaveProfile.last_crew(none).is_empty()).is_true()


func test_crew_voyage_keeps_the_names_and_resumes_with_any_crew_size() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	var voyage: VoyageSim = VoyageSim.new(1, 2, 44)
	voyage.coins = 210
	SaveProfile.set_crew_voyage(data, voyage.to_dict(), ["Ada", "Bo"])
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(data))
	var kept: Dictionary = SaveProfile.crew_voyage(SaveMigrations.migrate(parsed))
	assert_array(kept["crew"]).is_equal(["Ada", "Bo"])
	for players: int in range(1, 5):
		var back: VoyageSim = VoyageSim.from_dict(kept, players)
		assert_int(back.player_count).is_equal(players)
		assert_int(back.river_index).is_equal(1)
		assert_int(back.coins).is_equal(210)
	SaveProfile.set_crew_voyage(data, {})
	assert_bool(SaveProfile.crew_voyage(data).is_empty()).is_true()


func test_crew_id_is_made_once_and_kept() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	var id: String = SaveProfile.crew_id(data)
	assert_int(id.length()).is_equal(24)
	assert_str(SaveProfile.crew_id(data)).is_equal(id)
	assert_str(SaveProfile.crew_id(SaveMigrations.defaults())).is_not_equal(id)
	SaveProfile.set_last_crew(data, {"kind": "lobby", "id": "5"})
	assert_str(str(SaveProfile.last_crew(data)["id"])).is_equal("5")
	SaveProfile.record_voyage(data, 10, 1, 0, 0, true, 3)
	assert_int(SaveProfile.stats(data)["contracts_done"]).is_equal(3)
	assert_str(SaveProfile.crew_id(data)).is_equal(id)
