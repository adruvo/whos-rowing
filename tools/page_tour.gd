extends "res://tools/playtest_base.gd"
## The pages that are put together from data, with everything that can stand on them, as pictures:
##   --pages=ways       a crossroads for every big one, with all kinds of answers
##   --pages=crew       the crew list with the longest names
##   --pages=lost       a lost stage that opens the next one all the same
## With --lang=sk in Slovak. Fails when a text runs out of its card (tools/label_check.gd).

const NAMES: PackedStringArray = ["Ann", "Bartholomew", "Cid", "Dan"]
const HATS: PackedStringArray = ["sailor", "bucket", "chef", "straw"]


func _run() -> void:
	await _wait(1.0)
	var what: String = DevTools.argument(OS.get_cmdline_user_args(), "--pages")
	if what == "lost":
		await _lost()
	elif what == "crew":
		await _crew()
	else:
		await _ways()


## The list of the crew as the captain sees it, with the longest names there are.
func _crew() -> void:
	var session: NetSession = NetSession.new()
	session.host(EnetTransport.new("127.0.0.1", _port), "Maximiliana Ann", 0)
	for guest: String in ["Bartholomew Bono", "WWWWWWWWWWWWWWWW", "Dan"]:
		# The last one has lost the line.
		var peer: int = 0 if guest == "Dan" else 7 + session.roster.size()
		session.roster.append({"peer": peer, "name": guest, "hat": 2})
	session.pings = PackedInt32Array([0, 48, 121, 240])
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size.x = 780.0
	panel.position = Vector2(500.0, 200.0)
	var crew: CrewList = CrewList.new()
	panel.add_child(crew)
	crew.setup(session)
	get_tree().current_scene.add_child(panel)
	await _wait(0.6)
	await _shot("crew")
	panel.queue_free()
	session.close()


## A stage was lost and the next one is open all the same: the end says so.
func _lost() -> void:
	for stage: int in [1, 5]:
		var state: Dictionary = {
			"names": Array(NAMES),
			"hats": Array(HATS),
			"players": 4,
			"stage": stage,
			"won": false,
			"earned": 140,
			"delivered": 3,
			"swims": 6,
			"synced": 52,
			"away": [0, 0, 0, 0],
			"ready": [0, 0, 0, 0],
			"result": {"outcome": LegResult.Outcome.SUNK},
		}
		var keeper: VoyageKeeper = VoyageKeeper.new()
		keeper.opened_anyway = stage + 1
		var page: EndPanel = EndPanel.new()
		page.setup(state, PackedStringArray(), true, false, keeper)
		get_tree().current_scene.add_child(page)
		await _wait(0.8)
		await _shot("lost_%d" % stage)
		page.queue_free()
		await _wait(0.1)


func _ways() -> void:
	var pairs: Array[PackedInt32Array] = [
		[
			MixCode.with_visitor(
				_code(Vector2i(0, 2), StageDefs.Rule.ANIMALS, 0, 3, MixCode.Prize.NONE), 6
			),
			_code(Vector2i(2, 1), StageDefs.Rule.FRAGILE, TroubleDefs.Kind.CUSTOMS, -1, 1)
		],
		[
			_code(Vector2i(5, 3), StageDefs.Rule.PAIRS, TroubleDefs.Kind.CATFISH, -1, 2),
			_code(Vector2i(1, 0), StageDefs.Rule.HUSH, TroubleDefs.Kind.REGATTA, -1, 1)
		],
		[
			_code(Vector2i(4, 1), StageDefs.Rule.MELTS, TroubleDefs.Kind.LUNCH, 1, 4),
			_code(Vector2i(3, 2), StageDefs.Rule.NIGHT, TroubleDefs.Kind.WEDDING, -1, 2)
		],
		[
			_code(Vector2i(1, 1), StageDefs.Rule.POST, TroubleDefs.Kind.NONE, 5, 3),
			_code(Vector2i(4, 2), StageDefs.Rule.FRAGILE, TroubleDefs.Kind.BELL, 1, 4)
		],
	]
	var answers: Array[PackedInt32Array] = [
		[-1, -1, -1, -1], [1, 1, 0, 1], [0, 1, 0, 1], [0, -1, 1, -1]
	]
	for index: int in pairs.size():
		var state: Dictionary = {
			"names": Array(NAMES),
			"hats": Array(HATS),
			"players": 4,
			"bucket": 1 if index == 2 else -1,
			"away": [0, 0, 0, 0],
			"ready": [0, 0, 0, 0],
			"points": [-1, -1, -1, -1],
			"hurry": -1.0,
			"upgrades": {"tinker": 1, "smuggler": 2},
			"open": {"number": 4 + index, "buoys": 2, "ways": Array(pairs[index])},
		}
		var page: CrossroadsPanel = CrossroadsPanel.new()
		page.setup(state)
		get_tree().current_scene.add_child(page)
		await _wait(0.4)
		state["points"] = Array(answers[index])
		state["hurry"] = 3.4 if index > 0 else -1.0
		page.refresh(state)
		await _wait(0.8)
		await _shot("ways_%d" % index)
		page.queue_free()
		await _wait(0.1)


static func _code(place: Vector2i, rule: int, big: int, pair: int, prize: int) -> int:
	return MixCode.make(place, rule, big, pair, prize, 4)
