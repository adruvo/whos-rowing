class_name WeddingActor
extends TroubleActor
## The troll wedding (TroubleWedding): the cake on the bow with its candles, and at the end of the
## leg the rope with flags, Bartholomew and his bride on their stones and the guests on both banks.

const FLAMES: int = 8
## Drops of the jet from the pump to the cake.
const DROPS: int = 9
const GUESTS: PackedStringArray = ["bear", "penguin", "cow", "goose", "frog", "penguin"]
const TROLL: float = 1.5
const NOTE_HIGH: float = 0.75
## The table is so high that the cake shows over the heads of the crew.
const TABLE: float = 1.75
const CAKE_SIZE: float = 1.35

var _cake: Node3D
var _burnt: Node3D
var _flames: Array[Node3D] = []
var _drops: Array[Node3D] = []
var _hall: Node3D
var _couple: Array[Puppet] = []
var _guests: Array[Node3D] = []
var _notes: Array[Node3D] = []
var _rope: Node3D
var _smoke: float = 0.0
var _joy: float = 0.0


func spot() -> Vector3:
	if now.phase == TroubleRecord.Phase.BUSY:
		return _couple[0].global_position + Vector3.UP * 1.6
	return _cake.global_position + Vector3.UP * 0.8


func _build() -> void:
	_cake = Node3D.new()
	add_child(_cake)
	var table: Node3D = MeshKit.kept(["wedding table"], WeddingKit.table.bind(TABLE / CAKE_SIZE))
	_cake.add_child(table)
	_cake.add_child(MeshKit.kept(["wedding cake"], WeddingKit.cake.bind(false)))
	_cake.scale = Vector3.ONE * CAKE_SIZE
	_burnt = MeshKit.kept(["wedding cake burnt"], WeddingKit.cake.bind(true))
	_cake.add_child(_burnt)
	_burnt.scale = Vector3.ONE * 1.01
	for index: int in FLAMES:
		var tool: SurfaceTool = MeshKit.begin()
		WeddingKit.flame(tool)
		var flame: MeshInstance3D = WonderKit.lit(tool, 1.7)
		_cake.add_child(flame)
		var tier: Vector3 = WeddingKit.TIERS[index % 3]
		var turn: float = float(index) * 2.4
		flame.position = Vector3(cos(turn), 0.0, sin(turn)) * tier.x * 0.7
		flame.position.y = tier.y + tier.z
		_flames.append(flame)
	for index: int in DROPS:
		var drop: Node3D = MeshKit.kept(["cake drop"], WeddingKit.drop)
		drop.visible = false
		add_child(drop)
		_drops.append(drop)
	for player: int in stage.players.size():
		var tool: SurfaceTool = MeshKit.begin()
		TrollKit.note(tool, Color("ffd257"))
		var note: MeshInstance3D = WonderKit.lit(tool, 1.2)
		note.scale = Vector3.ONE * 2.6
		note.visible = false
		add_child(note)
		_notes.append(note)
	_build_hall()


func _build_hall() -> void:
	_hall = Node3D.new()
	add_child(_hall)
	var river: River = stage.river
	var y: float = StageRules.gate_y(river)
	var half: float = river.half_width_at(y)
	var middle: float = river.center_at(y)
	_rope = MeshKit.kept(
		["troll rope", snappedf(half, 0.1), false],
		TrollKit.line.bind(half, Vector2(-1.0, 1.0), false)
	)
	_hall.add_child(_rope)
	_rope.position = RiverScenery.to_world(river, Vector2(middle, y), TrollActor.ROPE_HIGH + 0.4)
	for side: int in 2:
		var out: float = float(side * 2 - 1)
		var post: Node3D = MeshKit.kept(["troll post"], TrollKit.post)
		_hall.add_child(post)
		post.position = RiverScenery.to_world(river, Vector2(middle + out * (half + 0.1), y), 0.0)
		var stone: MeshInstance3D = MeshKit.kept(["troll stone"], TrollKit.rock)
		_hall.add_child(stone)
		var at: Vector2 = Vector2(middle + out * maxf(half - 3.4, half * 0.6), y + 1.6)
		stone.position = RiverScenery.to_world(river, at, 0.0)
		stone.scale = Vector3.ONE * 1.3
		_couple.append(_troll(stone.position + Vector3.UP * 0.6, side == 1))
	for index: int in GUESTS.size():
		var out: float = -1.0 if index % 2 == 0 else 1.0
		var at: Vector2 = Vector2(
			middle + out * (half + 1.6 + 0.5 * float(index % 3)), y - 5.0 + 2.6 * float(index / 2)
		)
		var guest: Node3D = ActFigures.part(GUESTS[index])
		_hall.add_child(guest)
		guest.position = RiverScenery.to_world(river, at, 0.7)
		guest.rotation.y = out * PI * 0.5
		guest.scale = Vector3.ONE * 1.35
		_guests.append(guest)


func _troll(at: Vector3, is_bride: bool) -> Puppet:
	var troll: Puppet = Puppet.new()
	_hall.add_child(troll)
	troll.setup(
		"troll",
		TrollKit.trunk,
		TrollKit.skull,
		Vector3(0.0, 1.32, -0.12),
		TrollKit.RADII,
		TrollKit.SKIN,
		TrollKit.MOSS
	)
	for one: float in [-1.0, 1.0]:
		troll.add_arm(
			one,
			Vector3(0.5, 0.95, -0.08),
			Vector2(0.42, 0.42),
			0.13,
			[TrollKit.SKIN, TrollKit.SKIN.darkened(0.12)]
		)
	troll.position = at
	troll.scale = Vector3.ONE * (TROLL * (0.92 if is_bride else 1.0))
	troll.rotation.y = PI
	if is_bride:
		troll.wear(troll.head, "troll veil", WeddingKit.veil)
	else:
		troll.wear(troll.body, "troll bow", TrollKit.bow_tie)
		troll.wear(troll.arms[1].tip, "baton", TrollKit.baton).rotation.x = -1.2
	return troll


func hear(beat: Trouble.Beat, _who: int, by: int, _at: Vector2) -> void:
	match beat:
		Trouble.Beat.HURT:
			sounded.emit(&"goose_hiss", 0.1)
		Trouble.Beat.HIT:
			if now.phase == TroubleRecord.Phase.BUSY:
				_joy = 1.0
				sounded.emit(StringName("troll_note_%d" % (1 + now.count % 3)), 0.0)
			else:
				_smoke = 1.0
				sounded.emit(&"splash_mid" if by >= 0 else &"splash_small", 0.1)
				splashed.emit(_cake.global_position + Vector3.UP * 0.8, 0.8)
		Trouble.Beat.PLEASED:
			sounded.emit(&"troll_chord", 0.0)
		Trouble.Beat.WON:
			sounded.emit(&"troll_no", 0.0)


func _play(delta: float) -> void:
	_smoke = maxf(_smoke - delta, 0.0)
	_joy = maxf(_joy - delta, 0.0)
	_cake.global_position = on_deck(TroubleWedding.CAKE, 0.22 + TABLE)
	_cake.rotation.y = stage.boat_root.rotation.y
	var is_burning: bool = now.phase == TroubleRecord.Phase.HERE and now.count > 0
	_burnt.visible = now.progress > 0.55 or now.phase == TroubleRecord.Phase.WON
	for index: int in FLAMES:
		var flame: Node3D = _flames[index]
		flame.visible = is_burning and index < now.count
		var lick: float = 1.0 if Juice.reduced_motion else 1.0 + 0.18 * sin(_time * 9.0 + index)
		flame.scale = Vector3(1.5, 1.6 * lick, 1.5)
	if now.phase == TroubleRecord.Phase.PLEASED or now.phase == TroubleRecord.Phase.WON:
		outlasts = 7.0
		_cake.visible = age < 0.6 or now.phase == TroubleRecord.Phase.WON
		_rope.position.y -= delta * 1.4
	_spray(is_burning)
	_celebrate(delta)
	_show_notes()


## Whoever pumps while it burns has the hose on the cake.
func _spray(is_burning: bool) -> void:
	var is_on: bool = is_burning and stage.picture.player_job.has(Station.Job.PUMP)
	var from: Vector3 = on_deck(Station.PUMP_AT, 1.0)
	var to: Vector3 = _cake.global_position + Vector3.UP * 0.9
	for index: int in DROPS:
		_drops[index].visible = is_on
		if is_on:
			var part: float = fposmod(float(index) / float(DROPS) + _time * 1.5, 1.0)
			var arc: Vector3 = Vector3.UP * 5.2 * part * (1.0 - part)
			_drops[index].global_position = from.lerp(to, part) + arc


func _celebrate(delta: float) -> void:
	var is_due: bool = now.phase == TroubleRecord.Phase.BUSY and now.who == TroubleWedding.ALL
	var is_glad: bool = _joy > 0.0 or now.phase == TroubleRecord.Phase.PLEASED
	for index: int in _couple.size():
		var troll: Puppet = _couple[index]
		troll.look_at_point(stage.middle())
		troll.mood = FaceModel.Mood.CHEER if is_glad else FaceModel.Mood.HAPPY
		if now.phase == TroubleRecord.Phase.WON:
			troll.mood = FaceModel.Mood.OOPS
		var high: float = 1.35 if is_due or is_glad else 0.7
		var sway: float = 0.1 * sin(_time * (8.0 if is_glad else 2.4) + float(index))
		troll.hands[0] = Vector3(-0.6, high + sway, -0.25)
		troll.hands[1] = Vector3(0.6, high - sway, -0.25)
		troll.animate(delta)
	for index: int in _guests.size():
		var hop: float = absf(sin(_time * 5.0 + float(index) * 1.3)) if is_glad else 0.0
		_guests[index].scale = Vector3(1.35, 1.35 * (1.0 + 0.16 * hop), 1.35)


## Over every head, while the chord is due.
func _show_notes() -> void:
	var is_due: bool = now.phase == TroubleRecord.Phase.BUSY and now.who == TroubleWedding.ALL
	for slot: int in _notes.size():
		var is_here: bool = slot < stage.picture.player_state.size()
		is_here = is_here and stage.picture.player_state[slot] != CrewMember.State.AWAY
		_notes[slot].visible = is_due and is_here
		if _notes[slot].visible:
			_notes[slot].position = stage.head_of(slot) + Vector3.UP * NOTE_HIGH
