class_name CrewSim
extends RefCounted
## The player characters: sitting at an oar, walking on the deck and the dock, carrying
## crates, falling in, swimming, climbing back and pulling each other aboard.

const WALK_SPEED: float = 3.3
const CARRY_SPEED: float = 2.6
const SWIM_SPEED: float = 2.7
const SWIM_CARRY_SPEED: float = 2.0
const DECK_X: float = BoatSpec.HALF_WIDTH
const DECK_Y: float = BoatSpec.HALF_LENGTH
const DOCK_LEFT: float = -5.3
const DOCK_Y: float = 3.3
const SIT_REACH: float = 1.8
const GRAB_REACH: float = 1.5
const WATER_REACH: float = 2.4
const PULL_REACH: float = 2.8
const CLIMB_REACH: float = 0.8
const CLIMB_TICKS: int = 18
const RESCUE_DISTANCE: float = 38.0
const RESCUE_TICKS: int = 45
const STUN_TICKS: int = 16
## Value of a BAIL event with nothing in the bucket.
const DRY_BUCKET: float = -1.0
const STUN_KNOCK: float = 1.1
const PLACE_DISTANCE: float = 0.75
## A crate is thrown aboard from so far off the rail (m) by somebody who looks at the boat.
const TOSS_REACH: float = 2.6
const TOSS_FACING: float = 0.45
## With a ladder a swimmer is over the rail at once, with a boathook a person on the deck
## reaches crates this far out in the water.
const LADDER_TICKS: int = 3
const HOOK_REACH: float = 4.6

## Set by the leg from the boat's add-ons.
var has_ladder: bool = false
var has_hook: bool = false

var members: Array[CrewMember] = []
var events: Array[SimEvent] = []
## One bit per seat somebody else sits on right now (TroubleSim).
var taken_seats: int = 0
## Crates taken out of the water on this leg.
var fished: int = 0
## Hands on friends.
var pranks: Pranks = Pranks.new()
## Who let go of a crate on this tick, as (slot, ticks the arms went back). LegSim throws it.
var throwers: Array[Vector2i] = []


## Players start standing on the dock next to the boat.
func setup(count: int) -> void:
	members.clear()
	for slot: int in count:
		var member: CrewMember = CrewMember.new()
		member.slot = slot
		member.seat = slot
		member.position = Vector2(-2.2, -2.4 + 1.5 * float(slot))
		member.facing = -PI * 0.5
		members.append(member)
	pranks.fit(count)


## Somebody joined late: on the dock like everyone, or with a splash in the open boat.
func add_member(docked: bool) -> CrewMember:
	var member: CrewMember = CrewMember.new()
	member.slot = members.size()
	member.seat = member.slot
	member.position = Vector2(-2.2, 0.0) if docked else BoatSpec.seat_position(member.seat)
	member.state = CrewMember.State.STANDING if docked else CrewMember.State.SEATED
	members.append(member)
	pranks.fit(members.size())
	return member


## The player behind a slot is gone (a duck takes the seat) or back at it.
func set_away(slot: int, away: bool, boat: BoatSim, cargo: CargoSim, docked: bool) -> void:
	var member: CrewMember = members[slot]
	if (member.state == CrewMember.State.AWAY) == away:
		return
	if away and member.held >= 0:
		var crate: CrateState = cargo.crates[member.held]
		if docked:
			cargo.place_on_dock(crate, CrewMotion.clamp_docked(Vector2(-2.6, member.position.y)))
		elif member.state == CrewMember.State.SWIMMING:
			cargo.drop_in_water(crate, member.position)
		elif not cargo.place_on_deck(crate, member.position):
			cargo.drop_in_water(crate, boat.to_world(member.position))
		member.held = -1
	pranks.let_go(slot)
	member.state = CrewMember.State.AWAY if away else CrewMember.State.SEATED
	member.position = BoatSpec.seat_position(member.seat)
	member.facing = 0.0
	member.stun = 0
	member.scoop = 0
	member.timer = 0


func is_away(slot: int) -> bool:
	return members[slot].state == CrewMember.State.AWAY


func active_count() -> int:
	var total: int = 0
	for member: CrewMember in members:
		total += 1 if member.state != CrewMember.State.AWAY else 0
	return total


## Everybody who is here sits. An empty boat is not ready.
func seated_count() -> int:
	var seated: int = 0
	for member: CrewMember in members:
		seated += 1 if member.state == CrewMember.State.SEATED else 0
	return seated


func all_seated() -> bool:
	for member: CrewMember in members:
		if member.state != CrewMember.State.SEATED and member.state != CrewMember.State.AWAY:
			return false
	return active_count() > 0


## Where people stand on the deck and can look after the cargo, in boat axes.
func standing_spots() -> PackedVector2Array:
	var spots: PackedVector2Array = PackedVector2Array()
	for member: CrewMember in members:
		if member.state == CrewMember.State.STANDING and member.stun <= 0:
			spots.append(member.position)
	return spots


func total_swims() -> int:
	var total: int = 0
	for member: CrewMember in members:
		total += member.swims
	return total


## One tick. docked: the boat is moored and the dock can be walked on.
## knock: change of the boat's velocity on this tick, in boat axes.
func step(
	inputs: Array[PlayerInput],
	boat: BoatSim,
	river: River,
	cargo: CargoSim,
	docked: bool,
	knock: Vector2,
	bilge: Bilge = null
) -> void:
	throwers.clear()
	for member: CrewMember in members:
		if member.state == CrewMember.State.AWAY:
			continue
		var input: PlayerInput = inputs[member.slot]
		var interact: bool = input.interact != member.last_interact
		var grab: bool = input.grab != member.last_grab
		member.last_interact = input.interact
		member.last_grab = input.grab
		match member.state:
			CrewMember.State.SEATED:
				if interact:
					pranks.unload(member, cargo)
					_stand_up(member, boat)
			CrewMember.State.STANDING:
				if not docked and bilge != null:
					_bail(member, input, boat, bilge)
				var pulled: int = 0 if docked else CrewMotion.swing(member, input.row)
				_step_standing(member, input, boat, cargo, docked, knock)
				if pulled > 0 and member.held >= 0 and member.state == CrewMember.State.STANDING:
					throwers.append(Vector2i(member.slot, pulled))
					continue
				if interact and member.state == CrewMember.State.STANDING:
					_try_sit(member, boat, docked)
				if grab and member.state == CrewMember.State.STANDING:
					_grab_or_place(member, boat, cargo, docked)
			CrewMember.State.SWIMMING:
				_step_swimming(member, input, boat, river, cargo, grab)
			CrewMember.State.CLIMBING:
				member.timer -= 1
				if member.timer <= 0:
					member.state = CrewMember.State.STANDING
					_emit(SimEvent.Type.CLIMB, member.slot, 0.0, boat.to_world(member.position))
	pranks.step(self, cargo, knock.length())


## Sits everybody down for the cast off. Carried crates go on the deck or stay behind.
func seat_all(cargo: CargoSim) -> void:
	for member: CrewMember in members:
		if member.state == CrewMember.State.AWAY:
			continue
		if member.held >= 0:
			var crate: CrateState = cargo.crates[member.held]
			if member.position.x < -DECK_X or not cargo.place_on_deck(crate, member.position):
				cargo.place_on_dock(crate, member.position)
			member.held = -1
		member.state = CrewMember.State.SEATED
		member.position = BoatSpec.seat_position(member.seat)
		member.stun = 0
		member.facing = 0.0


## A low bridge knocks everyone who stands into the water, and crates off heads.
func bonk_standing(boat: BoatSim, cargo: CargoSim = null) -> int:
	var bonked: int = 0
	for member: CrewMember in members:
		if member.state == CrewMember.State.SEATED and cargo != null:
			pranks.unload(member, cargo)
		if member.state == CrewMember.State.STANDING:
			_emit(SimEvent.Type.BONK, member.slot, 0.0, boat.to_world(member.position))
			_fall_in(member, boat, Vector2(0.0, -BoatSpec.HALF_LENGTH - 0.8))
			bonked += 1
	return bonked


## The boat rocked over: everyone who stands goes over the low side.
func tip_standing(boat: BoatSim, cargo: CargoSim, side: float) -> int:
	var tipped: int = 0
	for member: CrewMember in members:
		if member.state == CrewMember.State.STANDING:
			if member.held >= 0:
				cargo.drop_in_water(cargo.crates[member.held], boat.to_world(member.position))
				member.held = -1
			_fall_in(member, boat, Vector2(side * (BoatSpec.HALF_WIDTH + 0.9), 0.0))
			tipped += 1
	return tipped


## How the crew holds the tiller: the sum of the walk keys of everyone at it, -1 to 1.
func helm(inputs: Array[PlayerInput]) -> float:
	var total: float = 0.0
	for member: CrewMember in members:
		if member.state != CrewMember.State.STANDING:
			continue
		var input: PlayerInput = inputs[member.slot]
		if CrewMotion.holds_tiller(member, input.back):
			total += input.move.x
	return clampf(total, -1.0, 1.0)


## Somebody stands at the stern, where the tiller is.
func someone_at_stern() -> bool:
	for member: CrewMember in members:
		if member.state == CrewMember.State.STANDING and CrewMotion.is_at_stern(member.position):
			return true
	return false


## Somebody stands at the bow, where the perch is.
func someone_at_bow() -> bool:
	for member: CrewMember in members:
		if member.state == CrewMember.State.STANDING and CrewMotion.is_at_bow(member.position):
			return true
	return false


## Somebody is on their feet on the deck.
func someone_standing() -> bool:
	for member: CrewMember in members:
		if member.state == CrewMember.State.STANDING:
			return true
	return false


## Everyone who stands is thrown down (waterfall landing).
func stun_standing(slide: Vector2) -> void:
	for member: CrewMember in members:
		if member.state == CrewMember.State.STANDING:
			member.stun = STUN_TICKS
			member.slide = slide


func _stand_up(member: CrewMember, boat: BoatSim) -> void:
	member.state = CrewMember.State.STANDING
	member.position = CrewMotion.stand_spot(member.seat)
	_emit(SimEvent.Type.STAND, member.slot, 0.0, boat.to_world(member.position))


func _try_sit(member: CrewMember, boat: BoatSim, docked: bool) -> void:
	var seat_at: Vector2 = BoatSpec.seat_position(member.seat)
	if not CrewMotion.can_sit(member, docked) or taken_seats & (1 << member.seat):
		_emit(SimEvent.Type.DENY, member.slot, 0.0, boat.to_world(member.position))
		return
	member.state = CrewMember.State.SEATED
	member.position = seat_at
	member.facing = 0.0
	_emit(SimEvent.Type.SIT, member.slot, 0.0, boat.to_world(seat_at))


func _step_standing(
	member: CrewMember,
	input: PlayerInput,
	boat: BoatSim,
	cargo: CargoSim,
	docked: bool,
	knock: Vector2
) -> void:
	if not docked and knock.length() > STUN_KNOCK:
		member.stun = STUN_TICKS
		member.slide = -knock * 0.8
	var move: Vector2 = input.move if member.scoop == 0 else Vector2.ZERO
	if not docked and CrewMotion.holds_tiller(member, input.back):
		move = Vector2.ZERO
	CrewMotion.walk(member, move, boat.heading, docked)
	if docked:
		return
	var at: Vector2 = member.position
	if CrewMotion.is_off_deck(at):
		_fall_in(member, boat, at.normalized() * 0.8)
		if member.held >= 0 and member.stun > 0:
			cargo.drop_in_water(cargo.crates[member.held], member.position)
			member.held = -1
		member.stun = 0


func _bail(member: CrewMember, input: PlayerInput, boat: BoatSim, bilge: Bilge) -> void:
	if CrewMotion.bail(member, input.row):
		# Nobody stops anybody from emptying a dry boat (ErrandDefs.Errand.BUCKET).
		var level: float = bilge.level if bilge.scoop() else DRY_BUCKET
		_emit(SimEvent.Type.BAIL, member.slot, level, boat.to_world(member.position))


func _fall_in(member: CrewMember, boat: BoatSim, push: Vector2) -> void:
	member.state = CrewMember.State.SWIMMING
	member.scoop = 0
	member.charge = 0
	member.position = boat.to_world(member.position + push)
	member.swims += 1
	member.timer = 0
	pranks.let_go(member.slot)
	_emit(SimEvent.Type.SPLASH, member.slot, 1.0, member.position)


func _step_swimming(
	member: CrewMember, input: PlayerInput, boat: BoatSim, river: River, cargo: CargoSim, grab: bool
) -> void:
	CrewMotion.swim(member, input.move, boat.heading, river)
	var at: Vector2 = member.position
	if grab:
		_swim_grab(member, cargo)
	var local: Vector2 = boat.to_local(at)
	if CrewMotion.is_at_hull(local) and not boat.is_airborne():
		member.state = CrewMember.State.CLIMBING
		member.timer = LADDER_TICKS if has_ladder else CLIMB_TICKS
		member.position = CrewMotion.climb_spot(local)
		return
	if absf(boat.position.y - at.y) > RESCUE_DISTANCE:
		member.timer += 1
		if member.timer >= RESCUE_TICKS:
			_rescue(member, boat, cargo)
	else:
		member.timer = 0


## Something that swims or hangs on a buoy.
static func _nearest_afloat(cargo: CargoSim, at: Vector2, reach: float) -> CrateState:
	var crate: CrateState = cargo.nearest(CrateState.Zone.WATER, at, reach)
	return crate if crate != null else cargo.nearest(CrateState.Zone.MOORED, at, reach)


func _swim_grab(member: CrewMember, cargo: CargoSim) -> void:
	if member.held >= 0:
		cargo.drop_in_water(cargo.crates[member.held], member.position)
		member.held = -1
		return
	var crate: CrateState = _nearest_afloat(cargo, member.position, WATER_REACH)
	if crate == null:
		_emit(SimEvent.Type.DENY, member.slot, 0.0, member.position)
		return
	cargo.pick_up(crate, member.slot)
	member.held = crate.id
	fished += 1
	_emit(SimEvent.Type.GRAB, member.slot, 0.0, member.position)


## A duck brings a swimmer who is hopelessly far away back to the seat.
func _rescue(member: CrewMember, boat: BoatSim, cargo: CargoSim) -> void:
	if member.held >= 0:
		var crate: CrateState = cargo.crates[member.held]
		crate.zone = CrateState.Zone.LOST
		crate.holder = -1
		cargo.events.append(
			SimEvent.create(SimEvent.Type.CRATE_LOST, crate.id, 0.0, member.position)
		)
		member.held = -1
	member.state = CrewMember.State.SEATED
	member.position = BoatSpec.seat_position(member.seat)
	member.timer = 0
	_emit(SimEvent.Type.RESCUE, member.slot, 0.0, boat.position)


func _grab_or_place(member: CrewMember, boat: BoatSim, cargo: CargoSim, docked: bool) -> void:
	var here: Vector2 = boat.to_world(member.position)
	if member.stun > 0:
		return
	if member.held >= 0:
		if not pranks.grab(member, self, cargo, boat, docked):
			_place(member, boat, cargo, docked)
		return
	var world: Vector2 = here
	if not docked:
		for other: CrewMember in members:
			var swimming: bool = other.state == CrewMember.State.SWIMMING
			if swimming and other.position.distance_to(world) < PULL_REACH:
				other.state = CrewMember.State.STANDING
				other.position = member.position * 0.7
				other.stun = 6
				other.slide = Vector2.ZERO
				_emit(SimEvent.Type.PULL, other.slot, float(member.slot), here)
				return
	if pranks.grab(member, self, cargo, boat, docked):
		return
	var crate: CrateState = null
	if docked:
		crate = cargo.nearest(CrateState.Zone.DOCK, member.position, GRAB_REACH)
	elif CrewMotion.looks_out(member):
		crate = _nearest_afloat(cargo, world, HOOK_REACH if has_hook else WATER_REACH)
		fished += 1 if crate != null else 0
	if crate == null:
		crate = cargo.nearest(CrateState.Zone.DECK, member.position, GRAB_REACH)
	if crate == null and not docked:
		crate = _nearest_afloat(cargo, world, HOOK_REACH if has_hook else WATER_REACH)
		fished += 1 if crate != null else 0
	if crate == null:
		_emit(SimEvent.Type.DENY, member.slot, 0.0, here)
		return
	cargo.pick_up(crate, member.slot)
	member.held = crate.id
	_emit(SimEvent.Type.GRAB, member.slot, 0.0, here)


func _place(member: CrewMember, boat: BoatSim, cargo: CargoSim, docked: bool) -> void:
	var crate: CrateState = cargo.crates[member.held]
	var target: Vector2 = member.position + member.facing_vector() * PLACE_DISTANCE
	var here: Vector2 = boat.to_world(target)
	var on_deck: bool = absf(target.x) <= DECK_X and absf(target.y) <= DECK_Y
	var facing: Vector2 = member.facing_vector()
	if docked and member.position.x < -DECK_X and facing.x > TOSS_FACING:
		# From the edge of the dock a crate flies aboard, nobody has to walk in with it.
		var spot: Vector2 = cargo.free_spot(member.position.y + facing.y)
		if member.position.x < -DECK_X - TOSS_REACH or spot == Vector2.INF:
			_emit(SimEvent.Type.DENY, member.slot, 0.0, here)
			return
		cargo.place_on_deck(crate, spot)
	elif docked and target.x < -DECK_X:
		cargo.place_on_dock(crate, CrewMotion.clamp_docked(target))
	elif on_deck:
		if not cargo.place_on_deck(crate, target):
			_emit(SimEvent.Type.DENY, member.slot, 0.0, here)
			return
	elif docked:
		_emit(SimEvent.Type.DENY, member.slot, 0.0, here)
		return
	else:
		cargo.drop_in_water(crate, here)
	member.held = -1
	var is_over: bool = crate.zone == CrateState.Zone.WATER
	var where: float = Incident.OVER_THE_RAIL if is_over else float(crate.level)
	_emit(SimEvent.Type.PLACE, member.slot, where, here)


func _emit(type: int, who: int, value: float, position: Vector2) -> void:
	events.append(SimEvent.create(type, who, value, position))
