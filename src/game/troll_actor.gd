class_name TrollActor
extends TroubleActor
## Bartholomew (TroubleTroll) on his stone in the river: bridge troll by birth, conductor by heart.
## A rope with flags from bank to bank, a baton in one paw and a board with the notes he still
## wants. He points, he beats time, he weeps with joy. Whoever goes by unasked finds him asleep.

const ROPE_HIGH: float = 1.15
const NOTE_COUNT: int = 4
## The stone sticks out of the water by so much.
const TOP: float = 0.62
const SIZE: float = 1.5
## The note over the head of whoever he means: so big, so high over the crown (m).
const CUE_SIZE: float = 2.9
const CUE_HIGH: float = 0.75

var _troll: Puppet
var _stone: Node3D
var _rope: Node3D
var _chain: Node3D
var _halves: Array[Node3D] = []
var _notes: Array[Node3D] = []
## One per player, over the heads.
var _cues_up: Array[Node3D] = []
var _board: Node3D
var _bow: Node3D
var _bandage: Node3D
var _cap: Node3D
var _seat: CrateModel
var _loot: CrateModel
var _receipt: Node3D
var _drop: float = 0.0
var _snap: float = -1.0
var _scold: float = 0.0
var _joy: float = 0.0
var _half: float = 8.0


func spot() -> Vector3:
	return _troll.global_position + Vector3.UP * 1.6


func _build() -> void:
	var side: float = now.side()
	_half = stage.river.half_width_at(now.place.y)
	_stone = Node3D.new()
	add_child(_stone)
	_stone.position = RiverScenery.to_world(stage.river, now.place, 0.0)
	var rock: MeshInstance3D = MeshKit.kept(["troll stone"], TrollKit.rock)
	rock.scale = Vector3(1.4, 1.12, 1.4)
	_stone.add_child(rock)
	_troll = Puppet.new()
	_stone.add_child(_troll)
	_troll.setup(
		"troll",
		TrollKit.trunk,
		TrollKit.skull,
		Vector3(0.0, 1.32, -0.12),
		TrollKit.RADII,
		TrollKit.SKIN,
		TrollKit.MOSS
	)
	for one: float in [-1.0, 1.0]:
		_troll.add_arm(
			one,
			Vector3(0.5, 0.95, -0.08),
			Vector2(0.42, 0.42),
			0.13,
			[TrollKit.SKIN, TrollKit.SKIN.darkened(0.12)]
		)
	_troll.position.y = TOP
	_troll.scale = Vector3.ONE * SIZE
	var baton: Node3D = _troll.wear(_troll.arms[1].tip, "baton", TrollKit.baton)
	baton.rotation.x = -1.2
	_bow = _troll.wear(_troll.body, "troll bow", TrollKit.bow_tie)
	_bandage = _troll.wear(_troll.head, "troll bandage", TrollKit.plaster)
	_cap = _troll.wear(_troll.head, "troll crown", TrollKit.gold_cap)
	_build_rope()
	_build_board(side)
	_receipt = MeshKit.kept(["troll receipt"], TrollKit.paper, false)
	add_child(_receipt)
	_receipt.visible = false


## Three ropes: the one across the river, and its two halves for when it breaks.
func _build_rope() -> void:
	var middle: float = stage.river.center_at(now.place.y) - now.place.x
	for is_iron: bool in [false, true]:
		var whole: MeshInstance3D = MeshKit.kept(
			["troll rope", snappedf(_half, 0.1), is_iron],
			TrollKit.line.bind(_half, Vector2(-1.0, 1.0), is_iron)
		)
		_stone.add_child(whole)
		whole.position = Vector3(middle, ROPE_HIGH, 0.0)
		if is_iron:
			_chain = whole
		else:
			_rope = whole
	for end: float in [-1.0, 1.0]:
		var part: Vector2 = Vector2(minf(end, 0.0), maxf(end, 0.0))
		var half: MeshInstance3D = MeshKit.kept(
			["troll half", snappedf(_half, 0.1), end], TrollKit.line.bind(_half, part, false)
		)
		var pivot: Node3D = Node3D.new()
		_stone.add_child(pivot)
		pivot.position = Vector3(middle + end * _half, ROPE_HIGH, 0.0)
		half.position.x = -end * _half
		pivot.add_child(half)
		pivot.visible = false
		_halves.append(pivot)
		var post: MeshInstance3D = MeshKit.kept(["troll post"], TrollKit.post)
		_stone.add_child(post)
		post.position = Vector3(middle + end * (_half + 0.1), -0.4, 0.0)


func _build_board(side: float) -> void:
	_board = MeshKit.kept(["troll board"], TrollKit.board)
	_stone.add_child(_board)
	_board.position = Vector3(-side * 1.95, 0.1, 0.3)
	_board.scale = Vector3.ONE * 1.4
	_board.rotation.y = -side * 0.35
	for index: int in NOTE_COUNT:
		var dark: MeshInstance3D = MeshKit.kept(
			["troll note", 0], TrollKit.note.bind(Color("4a3a30")), false
		)
		var tool: SurfaceTool = MeshKit.begin()
		TrollKit.note(tool, Color("ffd257"))
		var lit: MeshInstance3D = WonderKit.lit(tool, 1.5)
		for one: MeshInstance3D in [dark, lit]:
			_board.add_child(one)
			one.position = Vector3(-0.51 + 0.34 * float(index), 1.62, 0.09)
		_notes.append(dark)
		_notes.append(lit)
	for player: int in stage.players.size():
		var tool: SurfaceTool = MeshKit.begin()
		TrollKit.note(tool, Color("ffd257"))
		var over: MeshInstance3D = WonderKit.lit(tool, 1.2)
		over.scale = Vector3.ONE * CUE_SIZE
		over.visible = false
		add_child(over)
		_cues_up.append(over)


func dress() -> void:
	_bow.visible = now.mood == TroubleRecord.Mood.PLEASED
	_bandage.visible = now.mood == TroubleRecord.Mood.BEATEN
	_cap.visible = now.mood == TroubleRecord.Mood.WON
	var is_chained: bool = now.mood == TroubleRecord.Mood.BEATEN
	_chain.visible = is_chained
	_rope.visible = not is_chained
	var has_seat: bool = now.mood in [TroubleRecord.Mood.PLEASED, TroubleRecord.Mood.WON]
	if has_seat and _seat == null and stage.types.size() > 0:
		_seat = make_crate(0)
		_seat.reparent(_stone, false)
		_seat.position = Vector3(0.0, TOP - 0.06, 0.2)
	if _seat != null:
		_seat.visible = has_seat


func hear(beat: Trouble.Beat, who: int, _by: int, _at: Vector2) -> void:
	match beat:
		Trouble.Beat.MOVES:
			_troll.kick(-0.2)
			sounded.emit(&"troll_tap", 0.05)
		Trouble.Beat.HIT:
			_joy = 0.9
			_troll.kick(0.35)
			sounded.emit(StringName("troll_note_%d" % clampi(now.count, 0, 3)), 0.0)
		Trouble.Beat.SLIP:
			_scold = 1.0
			_troll.kick(0.5)
			_troll.look_at_point(stage.head_of(who))
			sounded.emit(&"troll_no", 0.06)


func _play(delta: float) -> void:
	_scold = maxf(_scold - delta, 0.0)
	_joy = maxf(_joy - delta, 0.0)
	if is_asleep:
		_sleep()
	else:
		match now.phase:
			TroubleRecord.Phase.COMING:
				_wait_for()
			TroubleRecord.Phase.HERE:
				_conduct(delta)
			TroubleRecord.Phase.BEATEN:
				_lose()
			TroubleRecord.Phase.PLEASED:
				_let_go()
			TroubleRecord.Phase.WON:
				_collect(delta)
	_show_rope(delta)
	_show_notes()
	_point_out()
	_troll.animate(delta)


## Notes to sing: the lamps of his board. Lit ones have been heard.
func _show_notes() -> void:
	var here: int = stage.picture.player_state.size()
	here -= stage.picture.player_state.count(CrewMember.State.AWAY)
	var need: int = TroubleTroll.notes(now, here == 1)
	for index: int in NOTE_COUNT:
		var is_lit: bool = index < now.count and not is_asleep
		_notes[index * 2].visible = index < need and not is_lit
		_notes[index * 2 + 1].visible = index < need and is_lit


## Everybody sees whose turn it is, so that everybody can shout it.
func _point_out() -> void:
	var is_on: bool = now.phase == TroubleRecord.Phase.HERE and not is_asleep
	for slot: int in _cues_up.size():
		var over: Node3D = _cues_up[slot]
		var is_here: bool = slot < stage.picture.player_state.size()
		is_here = is_here and stage.picture.player_state[slot] != CrewMember.State.AWAY
		over.visible = is_on and is_here and now.who in [slot, TroubleTroll.ALL]
		if over.visible:
			var hop: float = absf(sin(_time * 6.8)) * 0.22
			over.position = stage.head_of(slot) + Vector3.UP * (CUE_HIGH + hop)
			over.rotation.z = 0.2 * sin(_time * 6.8)


func _turn_to(point: Vector3) -> void:
	var way: Vector3 = point - _troll.global_position
	_troll.rotation.y = lerp_angle(_troll.rotation.y, atan2(-way.x, -way.z), 0.12)


## A boat! He clears his throat and waves the baton.
func _wait_for() -> void:
	_turn_to(stage.middle())
	_troll.look_at_point(stage.middle())
	_troll.mood = FaceModel.Mood.HAPPY
	_troll.hands[0] = Vector3(-0.62, 0.3, 0.0)
	var wave: float = sin(_time * 5.0)
	_troll.hands[1] = Vector3(0.72 + 0.16 * wave, 1.45, -0.25)
	if not is_waiting and cue(&"hello", 0.2):
		sounded.emit(&"troll_hello", 0.05)


func _conduct(_delta: float) -> void:
	_turn_to(stage.middle())
	var beat: float = sin(_time * 6.8)
	if _scold > 0.0:
		_troll.mood = FaceModel.Mood.ANGRY
		_troll.hands[0] = Vector3(-0.62, 0.35, 0.0)
		_troll.hands[1] = Vector3(0.45 + 0.12 * sin(_time * 24.0), 1.5, -0.45)
		return
	_troll.mood = FaceModel.Mood.CHEER if _joy > 0.0 else FaceModel.Mood.HAPPY
	if now.progress > 0.72 and _joy <= 0.0:
		_troll.mood = FaceModel.Mood.STRAIN
	if now.who == TroubleTroll.ALL:
		# Everybody!
		_troll.look_at_point(stage.middle())
		_troll.lean = Vector2(-0.16 + 0.05 * beat, 0.0)
		_troll.hands[0] = Vector3(-0.8, 1.55 + 0.14 * beat, -0.2)
		_troll.hands[1] = Vector3(0.8, 1.55 + 0.14 * beat, -0.2)
		return
	if now.who != TroubleRecord.NOBODY:
		# You there.
		var singer: Vector3 = stage.head_of(now.who)
		_troll.look_at_point(singer)
		_troll.lean = Vector2(0.24 + 0.04 * beat, 0.0)
		_troll.reach(1, singer)
		_troll.hands[1] = (
			_troll.hands[1].normalized() * (1.25 + 0.08 * beat) + Vector3(0.1, 0.5, 0.0)
		)
		_troll.hands[0] = Vector3(-0.55, 0.75, -0.35)
		return
	_troll.look_at_point(stage.middle())
	_troll.lean = Vector2(0.0, 0.07 * beat)
	_troll.hands[0] = Vector3(-0.5, 0.55, -0.4)
	_troll.hands[1] = Vector3(0.5, 0.9 + 0.12 * beat, -0.5)


## The rope is gone, the stone turned under him, and he sits in the river up to the belly.
func _lose() -> void:
	outlasts = 4.0
	if cue(&"snap", 0.0):
		_snap = 0.0
		_troll.kick(-0.8)
		sounded.emit(&"rope_snap", 0.04)
		sounded.emit(&"troll_no", 0.04)
	var way: Vector3 = Vector3(now.side() * 0.9, 0.0, 0.7)
	if age < 0.75:
		_troll.position = flight(Vector3(0.0, TOP, 0.0), way * 2.4 + Vector3.UP * 4.6, age)
		_troll.body.rotation = Vector3(age * 8.2, 0.0, 0.0)
		_troll.mood = FaceModel.Mood.PANIC
		return
	if cue(&"splash", 0.75):
		splashed.emit(_troll.global_position, 2.0)
		sounded.emit(&"splash_big", 0.06)
		_troll.lean = Vector2.ZERO
	_troll.position = way * 1.9 + Vector3.UP * (-0.55 + 0.05 * sin(_time * 2.0))
	_troll.mood = FaceModel.Mood.DIZZY if age < 2.6 else FaceModel.Mood.ANGRY
	_troll.look_at_point(stage.middle())
	_troll.hands[0] = Vector3(-0.7, 0.75, -0.2)
	_troll.hands[1] = Vector3(0.45, 1.65 + 0.12 * sin(_time * 15.0), -0.1)


## Moved to tears, or paid. Either way the rope comes down with a bow.
func _let_go() -> void:
	outlasts = 5.0
	_drop = minf(age * 1.6, 1.0)
	_troll.look_at_point(stage.middle())
	_turn_to(stage.middle())
	var is_paid: bool = now.goods >= 0
	if cue(&"glad", 0.1):
		_troll.kick(0.5)
		sounded.emit(&"troll_glad", 0.04)
		if not is_paid:
			sounded.emit(&"troll_chord", 0.0)
	if is_paid:
		_hold_loot(0.35)
	_troll.mood = FaceModel.Mood.CHEER
	var bow: float = sin(clampf((age - 0.9) / 1.3, 0.0, 1.0) * PI)
	_troll.lean = Vector2(0.95 * bow, 0.0)
	if not is_paid:
		# One paw on the heart.
		_troll.hands[0] = Vector3(-0.12, 0.75, -0.5)
	_troll.hands[1] = Vector3(0.85, 1.35 - 0.5 * bow + 0.1 * sin(_time * 9.0), -0.15)


## His patience is over. The dearest one, thank you, and here is the receipt.
func _collect(_delta: float) -> void:
	outlasts = 5.0
	_drop = clampf((age - 0.6) * 1.6, 0.0, 1.0)
	_turn_to(stage.middle())
	_troll.look_at_point(stage.middle())
	_troll.lean = Vector2.ZERO
	_troll.mood = FaceModel.Mood.HAPPY
	if cue(&"mine", 0.0):
		sounded.emit(&"troll_mine", 0.05)
	_hold_loot(0.55)
	_troll.hands[1] = Vector3(0.7, 1.35, -0.4)
	if age > 0.9 and age < 3.4:
		var from: Vector3 = _troll.to_global(Vector3(0.6, 1.5, -0.4))
		var part: float = clampf((age - 0.9) / 2.2, 0.0, 1.0)
		_receipt.visible = true
		_receipt.position = from.lerp(stage.middle(), part) + Vector3.UP * sin(part * PI) * 1.3
		_receipt.rotation = Vector3(0.5 * sin(_time * 5.0), _time * 1.6, 0.4 * cos(_time * 4.0))
	else:
		_receipt.visible = false


## The crate flies over to him and stays under his arm.
func _hold_loot(seconds: float) -> void:
	if _loot == null:
		_loot = make_crate(now.goods)
		if _loot == null:
			return
	var part: float = clampf(age / seconds, 0.0, 1.0)
	var arm: Vector3 = _troll.to_global(Vector3(-0.72, 0.42, -0.25))
	_loot.position = stage.middle().lerp(arm, part) + Vector3.UP * sin(part * PI) * 1.8
	_loot.rotation.y = _troll.rotation.y
	_troll.hands[0] = Vector3(-0.72, 0.82, -0.55)


func _sleep() -> void:
	_drop = 1.0
	_troll.mood = FaceModel.Mood.SLEEPY
	_troll.look_at_point(_troll.to_global(Vector3(0.0, 0.7, -2.0)))
	_troll.lean = Vector2(0.3 + 0.05 * sin(_time * 1.6), 0.25)
	_troll.rest_hands()
	if fmod(_time, 3.4) < 0.02 and is_visible_in_tree():
		sounded.emit(&"snore", 0.06)


func _show_rope(delta: float) -> void:
	var pull: float = 0.12
	if now.phase == TroubleRecord.Phase.HERE:
		pull += 2.3 * now.way + 0.05 * sin(_time * 21.0) * minf(now.way * 3.0, 1.0)
	var sway: float = 0.0 if Juice.reduced_motion else 0.05 * sin(_time * 1.8)
	for line: Node3D in [_rope, _chain]:
		line.scale.z = lerpf(line.scale.z, -pull, minf(delta * 9.0, 1.0))
		line.position.y = ROPE_HIGH + sway - _drop * 2.1
	if _snap < 0.0:
		return
	_snap += delta
	_rope.visible = false
	_chain.visible = false
	for index: int in 2:
		var end: float = -1.0 if index == 0 else 1.0
		var part: float = minf(_snap * 2.2, 1.0)
		_halves[index].visible = _snap < 3.0
		_halves[index].rotation.y = end * -1.35 * sin(part * PI * 0.5)
		_halves[index].position.y = (
			ROPE_HIGH + 0.5 * sin(part * PI) - 1.7 * smoothstep(0.5, 1.4, _snap)
		)
