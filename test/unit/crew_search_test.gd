extends GdUnitTestSuite
## The way back to a crew by direct address from the save (CrewSearch), and what is written there
## (CaptainWatch.way_back).


func test_an_old_save_knows_one_door_and_dials_at_once() -> void:
	var search: CrewSearch = CrewSearch.new(
		{"kind": "direct", "address": "10.0.0.7", "port": 24566}, 1000
	)
	var found: EnetTransport = search.step(1000)
	assert_str(found.address).is_equal("10.0.0.7")
	assert_int(found.port).is_equal(24566)


func test_without_an_answer_the_first_door_is_tried_the_plain_way() -> void:
	var crew: Dictionary = {
		"kind": "doors", "token": "t", "doors": [[0, "127.0.0.1", 25991], [1, "127.0.0.1", 25992]]
	}
	var search: CrewSearch = CrewSearch.new(crew, 1000)
	assert_object(search.step(1000)).is_null()
	assert_object(search.step(1000 + CrewSearch.LONGEST_MSEC - 1)).is_null()
	assert_int(search.step(1000 + CrewSearch.LONGEST_MSEC).port).is_equal(25991)


func test_a_broken_record_leads_nowhere_and_breaks_nothing() -> void:
	for doors: Variant in [null, 5, [], [["x"]], [[0, 7, 9]], [[0, "a", 0]], [[0, "a", 99999]]]:
		assert_array(DoorWatch.doors_of({"doors": doors})).is_empty()
	assert_array(DoorWatch.doors_of({"doors": [[1.0, "a", 80.0]]})).is_equal([[1, "a", 80]])


func test_a_crew_without_a_plan_has_no_way_back() -> void:
	assert_dict(CaptainWatch.new().way_back()).is_empty()
	assert_bool(CaptainWatch.new().can_follow()).is_false()
	var talk: CrewTalk = NetSession.new()
	assert_int(talk.role).is_equal(NetSession.Role.NONE)
