extends SceneTree
## What one stroke of one rower does to the boat in the first moments: how far it is from the same
## boat without that stroke. This is all that a guest's prediction of the boat could show earlier
## than the captain's word. Rows a leg, then rows it again with one stroke left out:
## godot --headless --path . -s res://tools/stroke_probe.gd -- [strokes per river] [players]

const SEED: int = 700
const SLOT: int = 1
## Ticks after the press at which the two boats are compared.
const LATER: PackedInt32Array = [4, 8, 12, 20]


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var strokes: int = words[0].to_int() if words.size() > 0 else 12
	var players: int = words[1].to_int() if words.size() > 1 else 4
	for river: int in RiverDefs.count():
		_measure(river, strokes, players)
	quit(0)


func _measure(river: int, strokes: int, players: int) -> void:
	var inputs: Array[Array] = []
	var presses: PackedInt32Array = PackedInt32Array()
	var truth: Array[Vector3] = []
	var hits: PackedInt32Array = PackedInt32Array()
	var leg: LegSim = _leg(river, players)
	var pilots: Array[AutoPilot] = []
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, SEED, 0.15))
	while not leg.is_done():
		var row: Array[PlayerInput] = []
		for slot: int in players:
			var copy: PlayerInput = PlayerInput.new()
			copy.copy_from(pilots[slot].step(leg))
			row.append(copy)
		inputs.append(row)
		leg.step(row)
		truth.append(_place(leg))
		hits.append(1 if leg.boat.touch != Vector2.ZERO else 0)
		for event: SimEvent in leg.events:
			if event.type == SimEvent.Type.STROKE and event.who == SLOT:
				presses.append(truth.size() - 1)
	var way: Array[PackedFloat32Array] = []
	var turn: Array[PackedFloat32Array] = []
	for late: int in LATER:
		way.append(PackedFloat32Array())
		turn.append(PackedFloat32Array())
	var knocked: int = 0
	var used: int = 0
	for index: int in strokes:
		var at: int = presses[int(
			float(presses.size() - 1) * float(index + 1) / float(strokes + 1)
		)]
		if at + LATER[-1] >= truth.size():
			continue
		used += 1
		var other: LegSim = _leg(river, players)
		for tick: int in at + LATER[-1] + 1:
			var row: Array[PlayerInput] = []
			row.assign(inputs[tick])
			if tick >= at:
				var idle: PlayerInput = PlayerInput.new()
				idle.interact = row[SLOT].interact
				idle.honk = row[SLOT].honk
				row[SLOT] = idle
			other.step(row)
			var slot: int = LATER.find(tick - at)
			if slot >= 0:
				var gap: Vector3 = _place(other) - truth[tick]
				way[slot].append(Vector2(gap.x, gap.y).length())
				turn[slot].append(absf(rad_to_deg(gap.z)))
			elif tick == at - 1:
				assert(_place(other).is_equal_approx(truth[tick]), "not the same boat")
		knocked += 1 if hits.slice(at, at + LATER[2]).has(1) else 0
	var line: String = "river %d, %d strokes, touching something %d:" % [river, used, knocked]
	for slot: int in LATER.size():
		way[slot].sort()
		turn[slot].sort()
		var most: int = way[slot].size() - 1
		line += (
			"  %d ms %.0f/%.0f cm %.1f/%.1f deg"
			% [
				LATER[slot] * 1000 / 30,
				way[slot][most / 2] * 100.0,
				way[slot][most] * 100.0,
				turn[slot][most / 2],
				turn[slot][most],
			]
		)
	print(line)


func _place(leg: LegSim) -> Vector3:
	return Vector3(leg.boat.position.x, leg.boat.position.y, leg.boat.heading)


func _leg(river: int, players: int) -> LegSim:
	return VoyageSim.create(river, players, SEED).leg
