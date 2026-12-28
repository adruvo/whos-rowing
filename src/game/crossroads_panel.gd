class_name CrossroadsPanel
extends GamePanel
## The crossroads of the open river (Crossroads), a page of its own after the boatyard: two
## signposts and the crew under them. Everybody points, everybody sees it, and when all arms are up
## there are a few seconds left to talk somebody out of it.

signal way_pressed(id: String)

const GAP: float = 40.0
const CREW: Vector2 = Vector2(1400.0, 224.0)

var _boards: Array[WayBoard] = []
var _codes: PackedInt32Array = PackedInt32Array()
var _names: PackedStringArray = PackedStringArray()
var _line: Label
var _crew: CourtStage
var _undrawn: int = 0
var _points: PackedInt32Array = PackedInt32Array()
var _state: Dictionary = {}


func setup(state: Dictionary) -> void:
	name = "CrossroadsPanel"
	_dim.color.a = 0.8
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	column.add_theme_constant_override("separation", 6)
	_names = VoyageState.strings(state, "names")
	var run: Dictionary = OpenNews.run(state)
	var title: Label = add_label(
		tr("WAY_TITLE").format({"number": VoyageState.number(run, "number")}), "HeaderLabel", false
	)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line = add_label("", "AccentLabel", false)
	_line.name = "Line"
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(GAP))
	column.add_child(row)
	_codes = OpenRun.codes(run, "ways", Mixer.WAYS)
	var upgrades: Dictionary = VoyageState.dictionary(state, "upgrades")
	var kit: String = OpenWater.next_kit(upgrades)
	var step: int = VoyageState.number(upgrades, kit) + 1
	for index: int in _codes.size():
		var board: WayBoard = WayBoard.new()
		board.setup(_codes[index], index, kit, step)
		board.pressed.connect(_on_way.bind(OpenWater.OFFER + str(index)))
		row.add_child(board)
		_boards.append(board)
	var here: PackedInt32Array = PackedInt32Array()
	for slot: int in VoyageState.number(state, "players"):
		if not VoyageState.is_set(state, "away", slot):
			here.append(slot)
	_crew = CourtStage.new(CREW, here, VoyageState.strings(state, "hats"))
	_crew.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_crew)
	# Who is still thinking. The line comes and goes, its place stays.
	add_waiting()
	_waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var foot: PanelContainer = PanelContainer.new()
	foot.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	foot.custom_minimum_size.y = 36.0
	column.add_child(foot)
	_waiting.reparent(foot, false)
	refresh(state)


func _ready() -> void:
	super()
	if not _boards.is_empty():
		UiOverlay.focus(_boards[0])


func _process(delta: float) -> void:
	super(delta)
	if _undrawn < _boards.size():
		_boards[_undrawn].show_picture(_codes[_undrawn])
		_undrawn += 1
	_say()


func _on_way(id: String) -> void:
	Audio.play_ui(&"ui_confirm")
	way_pressed.emit(id)


func refresh(state: Dictionary) -> void:
	_state = state
	var before: PackedInt32Array = _points
	_points = PackedInt32Array()
	var raw: Variant = state.get("points", [])
	var list: Array = raw if raw is Array else []
	for slot: int in mini(list.size(), BoatSpec.MAX_SEATS):
		var way: int = list[slot] if list[slot] is int else Crossroads.NOBODY
		_points.append(way if not VoyageState.is_set(state, "away", slot) else Crossroads.NOBODY)
	# Who has pointed is who the crew no longer waits for.
	var answered: Dictionary = state.duplicate()
	var flags: Array[int] = []
	for way: int in _points:
		flags.append(0 if way == Crossroads.NOBODY else 1)
	answered["ready"] = flags
	super(answered)
	var is_asked: bool = _points.count(Crossroads.NOBODY) < _points.size()
	var winner: int = Crossroads.winner(_points, _bucket()) if is_asked else Crossroads.NOBODY
	for index: int in _boards.size():
		var hands: PackedInt32Array = PackedInt32Array()
		for slot: int in _points.size():
			if _points[slot] == index:
				hands.append(slot)
		_boards[index].set_hands(hands, _names, index == winner)
	for slot: int in _points.size():
		if slot >= before.size() or before[slot] != _points[slot]:
			_crew.lean(slot, _points[slot])
	if before != _points and is_asked:
		Audio.play_sfx(&"place", 0.1)
	_say()


func _bucket() -> int:
	return VoyageState.number(_state, "bucket") if _state.has("bucket") else CourtSim.NOBODY


## What everybody waits for, and who has the last word.
func _say() -> void:
	var text: String = tr("WAY_POINT") + "   " + OpenNews.buoys(_state)
	var pointed: int = _points.size() - _points.count(Crossroads.NOBODY)
	if pointed > 0 and Crossroads.is_tie(_points):
		var bucket: int = _bucket()
		text = tr("WAY_TIE_DUCK")
		if bucket >= 0 and bucket < _points.size() and _points[bucket] != Crossroads.NOBODY:
			text = tr("WAY_TIE_BUCKET").format({"name": _name_of(bucket)})
	if _hurry >= 0.0 and _missing.is_empty():
		text += "   " + tr("WAY_SOON").format({"seconds": ceili(_hurry)})
	if _line.text != text:
		_line.text = text


func _name_of(slot: int) -> String:
	var known: String = _names[slot] if slot < _names.size() else ""
	return tr("LOBBY_ROWER" if known.is_empty() else known).left(CrewTags.LONGEST)
