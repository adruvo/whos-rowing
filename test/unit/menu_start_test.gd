extends GdUnitTestSuite
## The menu opens fast because it does not pull in the game: MenuBackdrop loads the river
## (MenuRiver) and MenuDoors the rooms behind the buttons (MenuRooms) later.

const MENU: String = "res://src/ui/main_menu/main_menu.gd"
const HEAVY: PackedStringArray = [
	"WorldView",
	"RiverScenery",
	"Look",
	"VoyageSim",
	"NetSession",
	"LobbyScreen",
	"MenuRiver",
	"MenuRooms"
]

var _dir: String


func before() -> void:
	_dir = create_temp_dir("menu_start")


func before_test() -> void:
	Save.use_path(_dir.path_join("save.json"))


## Class names in the code of a script, without its comments and texts.
func _words(path: String) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	var word: RegEx = RegEx.create_from_string("\\b[A-Z][A-Za-z0-9]+\\b")
	var texts: RegEx = RegEx.create_from_string('"[^"\\n]*"')
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		for hit: RegExMatch in word.search_all(texts.sub(line.get_slice("#", 0), "", true)):
			found[hit.get_string()] = true
	return found


func test_the_menu_does_not_load_the_game_with_it() -> void:
	var paths: Dictionary[String, String] = {}
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var id: String = entry["class"]
		paths[id] = entry["path"]
	var seen: Dictionary[String, bool] = {MENU: true}
	var open: PackedStringArray = [MENU]
	var names: PackedStringArray = PackedStringArray()
	while not open.is_empty():
		var path: String = open[open.size() - 1]
		open.remove_at(open.size() - 1)
		for id: String in _words(path):
			if paths.has(id) and not seen.has(paths[id]):
				seen[paths[id]] = true
				names.append(id)
				open.append(paths[id])
	assert_int(names.size()).is_greater(10)
	for id: String in HEAVY:
		assert_bool(names.has(id)).override_failure_message("the menu needs " + id).is_false()


func test_the_rooms_behind_the_buttons() -> void:
	var doors: MenuDoors = MenuDoors.open()
	assert_bool(doors is MenuRooms).is_true()
	assert_bool(doors.can_continue()).is_false()
	for screen: Control in [
		doors.voyage_screen(0),
		doors.lobby_screen(0, "", {}),
		doors.daily_screen(),
		doors.logbook_screen(),
		doors.settings_screen()
	]:
		assert_object(screen).is_not_null()
		add_child(screen)
		screen.free()


func test_a_light_door_leads_nowhere() -> void:
	var doors: MenuDoors = MenuDoors.new()
	assert_bool(doors.can_continue()).is_false()
	assert_object(doors.voyage_screen(0)).is_null()
	var live: MenuLive = auto_free(MenuLive.new())
	live.set_hat("")
	assert_bool(live.is_shown).is_false()


func test_the_picture_hides_the_river_until_it_lives() -> void:
	var backdrop: MenuBackdrop = auto_free(MenuBackdrop.new())
	add_child(backdrop)
	assert_bool(backdrop.is_covered()).is_true()
	var limit: int = Time.get_ticks_msec() + 30000
	while backdrop.is_covered() and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	assert_bool(backdrop.is_covered()).is_false()


func test_a_saved_voyage_of_an_unknown_river_is_nothing_to_go_on_with() -> void:
	assert_int(RiverDefs.saved_in({"river": "mellow"})).is_equal(0)
	assert_int(RiverDefs.saved_in({"river": "nile"})).is_equal(-1)
	assert_int(RiverDefs.saved_in({"river": 3})).is_equal(-1)
	assert_int(RiverDefs.saved_in({})).is_equal(-1)
