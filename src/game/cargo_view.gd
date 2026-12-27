class_name CargoView
extends Node3D
## The crates of a leg, wherever they are: on the dock, on deck, in somebody's hands or
## bobbing in the river. Reads snapshots, like WorldView which owns it.

## A crate came down in the river, at a place of the sim.
signal splashed(at: Vector2)

const CRATE_ARC: float = 1.6
## A crate that leaves the boat flies high and slowly enough for everybody to watch it go.
const FAREWELL_ARC: float = 3.2
const FAREWELL_SLOW: float = 1.7
## In the hands of somebody on a pier (m over the water).
const ON_PIER: float = 2.6

var _crates: Array[CrateModel] = []
var _height: PackedFloat32Array = PackedFloat32Array()
var _hops: Array[Hop] = []
var _zones: PackedByteArray = PackedByteArray()
var _time: float = 0.0
## How far a flight is, per crate, so it is smooth between two pictures (ticks).
var _flown: PackedFloat32Array = PackedFloat32Array()


func setup(types: PackedByteArray) -> void:
	for crate: CrateModel in _crates:
		crate.queue_free()
	_crates.clear()
	_hops.clear()
	_height.resize(types.size())
	_height.fill(0.0)
	_flown.resize(types.size())
	_flown.fill(0.0)
	for type: int in types:
		var crate: CrateModel = CrateModel.new()
		add_child(crate)
		crate.build(type)
		_crates.append(crate)
		_hops.append(Hop.new())


## The middles of all crates that can be seen, in the world.
func middles() -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	for crate: CrateModel in _crates:
		if crate.visible:
			found.append(crate.global_position + Vector3(0.0, CargoSim.SIZE * 0.5, 0.0))
	return found


## The middles of the goats, bottles and birds that look out of the crates that can be seen.
func riders() -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	for crate: CrateModel in _crates:
		if crate.visible and crate.has_rider():
			found.append(crate.to_global(Vector3(0.0, CrateModel.SIZE + 0.25, 0.0)))
	return found


func count() -> int:
	return _crates.size()


func kick(id: int, amount: float = 0.0) -> void:
	if id < 0 or id >= _crates.size():
		return
	if amount > 0.0:
		_crates[id].kick(amount)
	else:
		_crates[id].kick()


## Everything on deck jumps.
func jolt(amount: float) -> void:
	for id: int in mini(_crates.size(), _zones.size()):
		if _zones[id] == CrateState.Zone.DECK:
			_crates[id].kick(amount)


func render(
	river: River, snapshot: LegSnapshot, boat: Node3D, players: Array[CharacterModel], delta: float
) -> void:
	_time += delta
	_zones = snapshot.crate_zone
	for id: int in mini(_crates.size(), snapshot.crate_zone.size()):
		var crate: CrateModel = _crates[id]
		var zone: int = snapshot.crate_zone[id]
		crate.visible = zone != CrateState.Zone.LOST and zone != CrateState.Zone.HOLD
		if not crate.visible:
			continue
		crate.change_type(snapshot.crate_type[id])
		crate.show_mark(Mail.mark_in(snapshot.marks, id))
		crate.set_golden(snapshot.golden & (1 << id) != 0)
		crate.animate(delta, snapshot.crate_stress[id], snapshot.crate_condition[id])
		var last: Vector3 = crate.position
		var local: Vector2 = snapshot.crate_position[id]
		match zone:
			CrateState.Zone.DOCK:
				# Crates left behind stay on the dock, they do not sail along.
				var moored: Vector2 = LegSim.dock_position(river) + local
				crate.position = Vector3(moored.x, WorldView.DOCK_TOP, -moored.y)
				crate.rotation = Vector3.ZERO
				_height[id] = 0.0
			CrateState.Zone.DECK:
				_on_deck(snapshot, id, boat, delta)
			CrateState.Zone.HELD:
				var holder: int = _holder_of(snapshot, id)
				if holder >= 0 and holder < players.size():
					var lift: float = 2.02
					if snapshot.player_state[holder] == CrewMember.State.SWIMMING:
						lift = 0.5
					crate.position = players[holder].position + Vector3(0.0, lift, 0.0)
					if snapshot.player_charge[holder] > 0:
						# The arms are back: the crate waits behind the head.
						var pull: float = float(snapshot.player_charge[holder]) / ThrowAim.FULL
						crate.position += players[holder].basis.z * 0.55 * pull
					if snapshot.player_state[holder] == CrewMember.State.SEATED:
						# Somebody else put it there (Pranks): over the eyes, on the nodding head.
						crate.position = players[holder].crown() - Vector3(0.0, 0.3, 0.0)
					crate.rotation = Vector3(
						0.0, players[holder].rotation.y, sin(_time * 9.0) * 0.06
					)
			CrateState.Zone.AIR:
				_in_the_air(river, snapshot, id, delta)
			CrateState.Zone.MOORED:
				_on_a_buoy(river, snapshot.boat_position + local, id)
			CrateState.Zone.WATER:
				var at: Vector2 = snapshot.boat_position + local
				var bob: float = sin(_time * 2.4 + float(id)) * 0.05 - 0.42
				crate.position = RiverScenery.to_world(
					river, at, bob + WaterShape.height(river, at)
				)
				crate.rotation = Vector3(
					sin(_time * 1.7 + float(id)) * 0.2, float(id) * 1.3 + _time * 0.3, 0.25
				)
		var hop: Hop = _hops[id]
		var leaving: bool = zone == CrateState.Zone.WATER
		var was_flying: bool = hop.is_flying()
		if zone == CrateState.Zone.AIR:
			hop.settle(zone)
			continue
		if hop.was(CrateState.Zone.AIR):
			hop.settle(zone)
			if leaving:
				splashed.emit(Vector2(crate.position.x, -crate.position.z))
		crate.position = hop.move(
			zone,
			last,
			crate.position,
			FAREWELL_ARC if leaving else CRATE_ARC,
			delta,
			FAREWELL_SLOW if leaving else 1.0
		)
		if leaving and hop.is_flying():
			crate.rotation += Vector3(hop.left * 9.0, 0.0, hop.left * 7.0)
		elif leaving and was_flying:
			splashed.emit(Vector2(crate.position.x, -crate.position.z))


## Thrown (ThrowSim): from the hands over the water, in one arc. Without a flight of its own it is
## in the hands of somebody on a pier.
func _in_the_air(river: River, snapshot: LegSnapshot, id: int, delta: float) -> void:
	var crate: CrateModel = _crates[id]
	var at: Vector2 = snapshot.boat_position + snapshot.crate_position[id]
	var flight: ThrowRecord = snapshot.throw_of(id)
	if flight == null:
		crate.position = RiverScenery.to_world(river, at, ON_PIER)
		crate.rotation = Vector3.ZERO
		_flown[id] = 0.0
		return
	var told: float = float(flight.ticks)
	_flown[id] += delta * float(LegSim.TICKS_PER_SECOND)
	if absf(_flown[id] - told) > 4.0:
		_flown[id] = told
	_flown[id] = lerpf(_flown[id], told, minf(delta * 4.0, 1.0))
	var share: float = clampf(_flown[id] / float(maxi(flight.total, 1)), 0.0, 1.0)
	var length: float = float(flight.total) * 0.35
	var end: float = 1.1 if flight.is_aboard else 0.4
	var lift: float = lerpf(2.0, end, share) + ThrowRecord.lift(share, length)
	crate.position = RiverScenery.to_world(river, at, lift)
	crate.rotation = Vector3(-share * TAU, float(id), 0.0)


## Tied to a buoy, or in the chute of the mill.
func _on_a_buoy(river: River, at: Vector2, id: int) -> void:
	var crate: CrateModel = _crates[id]
	if river.arm_at(at) == RiverFork.Arm.MILL:
		crate.position = RiverScenery.to_world(river, at, 3.3)
		return
	var bob: float = sin(_time * 2.0 + float(id)) * 0.06 - 0.3
	crate.position = RiverScenery.to_world(river, at, bob + WaterShape.height(river, at))
	crate.rotation = Vector3(0.06 * sin(_time * 1.6), float(id), 0.08)


func _on_deck(snapshot: LegSnapshot, id: int, boat: Node3D, delta: float) -> void:
	var crate: CrateModel = _crates[id]
	var local: Vector2 = snapshot.crate_position[id]
	var level: float = float(snapshot.crate_level[id]) * CrateModel.SIZE
	_height[id] = move_toward(_height[id], level, delta * 5.0)
	var height: float = BoatModel.DECK_Y + 0.04 + _height[id]
	height += CrewPose.float_up(snapshot, id, 1.1 + level * 0.6)
	crate.position = boat.to_global(Vector3(local.x, height, -local.y))
	crate.rotation = boat.rotation
	if snapshot.air_ticks > 0:
		var tumble: float = CrewPose.float_up(snapshot, id + 3, 0.5)
		crate.rotation += Vector3(tumble, 0.0, -tumble * sin(float(id) * 2.0))


func _holder_of(snapshot: LegSnapshot, id: int) -> int:
	for slot: int in snapshot.player_held.size():
		if snapshot.player_held[slot] == id:
			return slot
	return -1
