class_name CrewMotion
extends RefCounted
## How a character moves, as pure functions. CrewSim uses them on the host and
## GuestPredictor runs the same ones for a guest's own character, so a prediction only
## differs from the host when something else (a knock, a friend) interfered.

## Nobody strolls at the dock.
const DOCK_HASTE: float = 1.4
## From the dock a rower hops onto the own seat from anywhere on it (m).
const DOCK_SIT_REACH: float = 8.0


## One tick on foot: lying down after a knock or walking. The move is a screen direction.
static func walk(member: CrewMember, move: Vector2, heading: float, docked: bool) -> void:
	if member.stun > 0:
		member.stun -= 1
		member.position += member.slide * BoatSim.DT
		member.slide = member.slide.move_toward(Vector2.ZERO, 0.14)
	else:
		var world: Vector2 = Vector2(move.x, -move.y).limit_length(1.0)
		if world.length() > 0.12:
			var local: Vector2 = turn_to_local(world, heading)
			var speed: float = CrewSim.CARRY_SPEED if member.held >= 0 else CrewSim.WALK_SPEED
			speed *= DOCK_HASTE if docked else 1.0
			if member.charge == 0:
				member.position += local * speed * BoatSim.DT
			member.facing = atan2(local.x, local.y)
	if docked:
		member.position = clamp_docked(member.position)


## One tick with a crate over the head and the row button down: the arms go back and the feet stand
## still. Returns the ticks they went back when the button is let go, else 0.
static func swing(member: CrewMember, row: float) -> int:
	if member.held < 0 or member.stun > 0:
		member.charge = 0
		return 0
	if row > OarSim.HOLD_THRESHOLD:
		member.charge = mini(member.charge + 1, ThrowAim.FULL)
		return 0
	var pulled: int = member.charge
	member.charge = 0
	return pulled


## At the rail with the face to the water: the hands reach for what floats there, not for the deck.
static func looks_out(member: CrewMember) -> bool:
	return (
		member.facing_vector().x * signf(member.position.x) > 0.5 and absf(member.position.x) > 0.4
	)


static func is_bailing(member: CrewMember, row: float) -> bool:
	return row > OarSim.HOLD_THRESHOLD and member.held < 0 and member.stun <= 0


## One tick with a bucket: standing, empty hands, the row button down. Returns true when
## a full bucket goes over the rail. A character that bails does not walk.
static func bail(member: CrewMember, row: float) -> bool:
	if not is_bailing(member, row):
		member.scoop = 0
		return false
	member.scoop += 1
	if member.scoop < Bilge.SCOOP_TICKS:
		return false
	member.scoop = 1
	return true


## One tick of swimming in world space: the current plus the swimmer's own strokes.
static func swim(member: CrewMember, move: Vector2, heading: float, river: River) -> void:
	var world: Vector2 = Vector2(move.x, -move.y).limit_length(1.0)
	var speed: float = CrewSim.SWIM_CARRY_SPEED if member.held >= 0 else CrewSim.SWIM_SPEED
	var at: Vector2 = member.position
	at += (river.water_velocity(at) + world * speed) * BoatSim.DT
	var edges: Vector2 = river.edges_at(at)
	at.x = clampf(at.x, edges.x + 0.5, edges.y - 0.5)
	member.position = at
	if world.length() > 0.12:
		var local: Vector2 = turn_to_local(world, heading)
		member.facing = atan2(local.x, local.y)


## A world direction in boat axes (x right, y forward).
static func turn_to_local(world: Vector2, heading: float) -> Vector2:
	var forward: Vector2 = Vector2(sin(heading), cos(heading))
	var right: Vector2 = Vector2(cos(heading), -sin(heading))
	return Vector2(world.dot(right), world.dot(forward))


## The tiller sits at the stern: standing there with empty hands and back held, a character
## holds it and does not walk (CrewSim lets it steer when the boat has one).
static func holds_tiller(member: CrewMember, back: float) -> bool:
	return (
		member.held < 0
		and member.stun <= 0
		and back > OarSim.HOLD_THRESHOLD
		and is_at_stern(member.position)
	)


static func is_at_stern(at: Vector2) -> bool:
	return at.y < -CrewSim.DECK_Y + 1.1 and absf(at.x) < 0.95


## The lookout perch is at the bow.
static func is_at_bow(at: Vector2) -> bool:
	return at.y > CrewSim.DECK_Y - 1.2 and absf(at.x) < 0.95


static func is_off_deck(at: Vector2) -> bool:
	return absf(at.x) > CrewSim.DECK_X or absf(at.y) > CrewSim.DECK_Y


## True when a swimmer at this point in boat axes can grab the rail.
static func is_at_hull(local: Vector2) -> bool:
	return (
		absf(local.x) < CrewSim.DECK_X + CrewSim.CLIMB_REACH
		and absf(local.y) < CrewSim.DECK_Y + CrewSim.CLIMB_REACH
	)


## Where a swimmer who grabbed the rail comes over it.
static func climb_spot(local: Vector2) -> Vector2:
	return Vector2(
		clampf(local.x, -CrewSim.DECK_X + 0.3, CrewSim.DECK_X - 0.3),
		clampf(local.y, -CrewSim.DECK_Y + 0.4, CrewSim.DECK_Y - 0.4)
	)


## Where a character lands after standing up from a seat.
static func stand_spot(seat: int) -> Vector2:
	return BoatSpec.seat_position(seat) * Vector2(0.5, 0.8)


static func can_sit(member: CrewMember, docked: bool = false) -> bool:
	var apart: float = member.position.distance_to(BoatSpec.seat_position(member.seat))
	var reach: float = DOCK_SIT_REACH if docked else CrewSim.SIT_REACH
	return member.held < 0 and member.stun <= 0 and apart <= reach


static func clamp_docked(at: Vector2) -> Vector2:
	if at.x < -CrewSim.DECK_X:
		return Vector2(maxf(at.x, CrewSim.DOCK_LEFT), clampf(at.y, -CrewSim.DOCK_Y, CrewSim.DOCK_Y))
	return Vector2(
		minf(at.x, CrewSim.DECK_X - 0.25), clampf(at.y, -CrewSim.DECK_Y + 0.3, CrewSim.DECK_Y - 0.3)
	)
