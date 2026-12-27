class_name BoatSim
extends RefCounted
## The boat as a 2D rigid body on the river plane. Oar forces act at the oar positions,
## so uneven rowing turns the boat. Water drag is strong sideways and weak forward, the
## current carries everything, rocks and banks bounce the hull and hurt it.
##
## heading 0 points downstream (+y); a positive heading is turned toward +x.

const DT: float = 1.0 / 30.0
const HULL_RADIUS: float = 1.25
const HULL_OFFSETS: PackedFloat32Array = [-2.2, 0.0, 2.2]
const ROCK_BOUNCE: float = 0.35
const BANK_BOUNCE: float = 0.15
const BRACE_DRAG: float = 300.0
const DAMAGE_SPEED: float = 2.2
const DAMAGE_PER_SPEED: float = 7.0
const AIR_TICKS: int = 36
const ANCHOR_IDLE_TICKS: int = 40
const ANCHOR_DRAG: float = 1.4
const MAX_SPEED: float = 14.0
## A boat that rubs on a rock and gets nowhere for this long is pinned. The river then
## lifts it over: rocks shrink to nothing within SQUEEZE_TICKS until it is free.
const PINNED_TICKS: int = 180
const SQUEEZE_TICKS: int = 90
const FREE_DISTANCE: float = 3.0
## The current swings a boat that lies across the river or points back up it around again,
## so a crew that only hammers the button still gets somewhere. Nothing happens below
## SWING_FROM (radians off the river), full strength is reached at SWING_FULL.
const SWING: float = 1.5
const SWING_FROM: float = 0.7
const SWING_FULL: float = 1.7
## Share of a forward stroke that is left when the bow points back up the river. Nobody
## gets stuck by rowing hard against the current.
const UPSTREAM: float = 0.35
## How much of that is left while the boat whirls after a push off the land.
const WHIRL_HOLD: float = 0.15
const WHIRL_HURT: float = 0.5
## How fast the ice slides a boat that leans on it toward the door (m/s).
const FLOE_FUNNEL: float = 1.6
## How fast ice that closes over a boat shoves it out (m/s). Several floes push at several places of
## the hull at once: without this a shut door threw the boat five meters back in a blink.
const FLOE_PUSH: float = 3.5
## Ice is slippery: a floe hurts the hull less than a rock.
const FLOE_DAMAGE: float = 0.35
## Somebody alone cannot hold a boat at a door and has nobody to call stop: floes the boat leans on
## give way to it, by so much of their size per second and at most, and close up again after it.
const FLOE_YIELD: float = 1.1
const FLOE_YIELD_MOST: float = 0.8
const FLOE_CLOSE: float = 0.6
## A boat on the ice bounces a little: touches this close together (ticks) are one.
const FLOE_GRACE: int = 15
## The current takes a slow boat along when somebody is alone in it: so much faster (m/s) runs the
## water for a boat that makes no way down the river, and nothing for one that makes LONE_WAY.
## A river slower than LONE_STILL has less of it, dead water carries nobody.
const LONE_FLOW: float = 1.7
const LONE_WAY: float = 3.2
const LONE_STILL: float = 0.4
## Rubber bumpers on the bow: bounce of a hit there.
const BUMPER_BOUNCE: float = 0.75
## How hard a tiller turns the boat, and the share of it that is left at a standstill.
const TILLER_TURN: float = 1.0
const TILLER_SLOW: float = 0.35
## The racing shell rocks back to level by this much per second.
const ROLL_SETTLE: float = 0.55
## A pushed boat slides past the rock it hung on: how fast that ends (share per second).
const EASE_SETTLE: float = 0.45

var position: Vector2 = Vector2.ZERO
var heading: float = 0.0
var velocity: Vector2 = Vector2.ZERO
var turn_rate: float = 0.0
var hull: float = BoatSpec.BASE_HULL
## Ticks left in the air after a waterfall. 0 = on the water.
var air_ticks: int = 0
## Strongest hit of the last step (m/s along the contact normal), 0 when there was none.
var bump: float = 0.0
var bump_point: Vector2 = Vector2.ZERO
## Set on the tick the boat lands after a waterfall: how hard it landed.
var landing: float = 0.0
## True on the tick the boat goes over a waterfall.
var went_over: bool = false
var anchored: bool = false
## Hull points lost on the last step.
var damage: float = 0.0
## Sideways rocking of the hull: -1 or 1 tips it (only a racing shell rocks).
var roll: float = 0.0
## Set by the leg every tick: how the tiller is held, -1 (toward -x) to 1.
var helm: float = 0.0
## True on a step that touched a floe.
var floe_hit: bool = false
## Where the banks and rocks touched on the last step push the hull to, zero in open water.
var touch: Vector2 = Vector2.ZERO
## Set by a push off (BankPush): how much smaller the rocks are for this boat until it is clear.
var ease: float = 0.0
## Seconds the boat still whirls after it was pushed off the land: the water hardly holds the
## turn and the current does not bring it round yet.
var whirl: float = 0.0
## Set by the leg every tick: somebody keeps the bow off with the pole, a hit there costs nothing.
var is_fended: bool = false
## Rocks this boat went through (River.rocks), and the one of the last step, -1 for none.
var broken: PackedInt32Array = PackedInt32Array()
var rammed: int = -1
## Set by the leg every tick: only one person is aboard. See FLOE_YIELD.
var lone: bool = false
## How much smaller the floes are for this boat right now, 0..1.
var yielding: float = 0.0
## Set by the leg every tick: here the boat hangs over the edge of a waterfall and waits (DeedSim),
## INF for nowhere. on_brink: it did so on the last step.
var brink: float = INF
var on_brink: bool = false
## Touched a floe on the tick before: only the first touch of a contact costs hull.
var _was_on_floe: bool = false

var _idle_ticks: int = 0
## Ticks since the boat last touched a floe.
var _off_floe: int = FLOE_GRACE
var _next_fall: int = 0
var _pinned_at: Vector2 = Vector2.ZERO
var _pinned_ticks: int = 0


func forward() -> Vector2:
	return Vector2(sin(heading), cos(heading))


func right() -> Vector2:
	return Vector2(cos(heading), -sin(heading))


func to_world(local: Vector2) -> Vector2:
	return position + right() * local.x + forward() * local.y


func to_local(world: Vector2) -> Vector2:
	var offset: Vector2 = world - position
	return Vector2(offset.dot(right()), offset.dot(forward()))


## A world direction expressed in boat axes (x right, y forward).
func direction_to_local(world: Vector2) -> Vector2:
	return Vector2(world.dot(right()), world.dot(forward()))


## World velocity of a point fixed to the boat, given as a world offset from the center.
func point_velocity(offset: Vector2) -> Vector2:
	return velocity + Vector2(offset.y, -offset.x) * turn_rate


## 0 = free or only just stuck, 1 = the river has lifted the boat off the rocks.
func squeeze() -> float:
	return clampf(float(_pinned_ticks - PINNED_TICKS) / float(SQUEEZE_TICKS), 0.0, 1.0)


## Puts the boat somewhere else on the river. The waterfalls before that place are behind it.
func put_at(river: River, place: Vector2) -> void:
	position = place
	_next_fall = 0
	while _next_fall < river.falls.size() and river.falls[_next_fall] <= place.y:
		_next_fall += 1


func is_airborne() -> bool:
	return air_ticks > 0


## Heading relative to the river direction, in radians.
func drift_angle(river: River) -> float:
	var tangent: Vector2 = river.tangent_at(position.y)
	return wrapf(heading - atan2(tangent.x, tangent.y), -PI, PI)


## One tick. forces holds the signed share of the oar force per seat (OarSim.force_factor),
## braces the blade drag per seat (OarSim.brace_factor).
func step(
	river: River,
	spec: BoatSpec,
	forces: PackedFloat32Array,
	braces: PackedFloat32Array,
	cargo_mass: float
) -> void:
	bump = 0.0
	damage = 0.0
	landing = 0.0
	went_over = false
	touch = Vector2.ZERO
	rammed = -1
	_was_on_floe = floe_hit
	floe_hit = false
	roll = move_toward(roll, 0.0, ROLL_SETTLE * DT)
	var mass: float = spec.mass(cargo_mass)
	var inertia: float = spec.inertia(cargo_mass)
	if air_ticks > 0:
		air_ticks -= 1
		if air_ticks == 0:
			landing = 2.4 * (1.0 + 1.3 * absf(sin(drift_angle(river))))
			velocity *= 0.7
			_damage(landing - 1.2, spec)
	else:
		_apply_forces(river, spec, forces, braces, mass, inertia)
	var speed: float = velocity.length()
	if speed > MAX_SPEED:
		velocity *= MAX_SPEED / speed
	position += velocity * DT
	heading = wrapf(heading + turn_rate * DT, -PI, PI)
	if position.distance_to(_pinned_at) > FREE_DISTANCE:
		_pinned_at = position
		_pinned_ticks = 0
	if air_ticks == 0:
		_collide_rocks(river, spec, mass, inertia)
		_collide_banks(river, spec, mass, inertia)
	on_brink = position.y >= brink and air_ticks == 0
	if on_brink:
		_hang(river)
	elif _next_fall < river.falls.size() and position.y >= river.falls[_next_fall]:
		_next_fall += 1
		air_ticks = AIR_TICKS
		went_over = true
		velocity += river.tangent_at(position.y) * 1.5


## Half of the boat is over the edge: it goes nowhere and turns its bow down the river.
func _hang(river: River) -> void:
	position.y = brink
	velocity = Vector2.ZERO
	turn_rate = -drift_angle(river) * 2.0


func _apply_forces(
	river: River,
	spec: BoatSpec,
	forces: PackedFloat32Array,
	braces: PackedFloat32Array,
	mass: float,
	inertia: float
) -> void:
	var ahead: Vector2 = forward()
	var side: Vector2 = right()
	var water: Vector2 = river.water_velocity(position)
	if lone:
		var down: Vector2 = river.tangent_at(position.y)
		var pull: float = LONE_FLOW * clampf(river.current_at(position.y) / LONE_STILL, 0.0, 1.0)
		water += down * pull * (1.0 - smoothstep(0.0, LONE_WAY, velocity.dot(down)))
	var relative: Vector2 = velocity - water
	var force: Vector2 = -ahead * relative.dot(ahead) * spec.drag_forward * mass
	force -= side * relative.dot(side) * spec.drag_sideways * mass
	force += ahead * spec.sail_force
	# The water of a whirlpool turns, and it takes the boat along.
	var hold: float = WHIRL_HOLD if whirl > 0.0 else 1.0
	var torque: float = (river.swirl_at(position) - turn_rate) * spec.drag_turn * hold * inertia
	if helm != 0.0:
		var way: float = clampf(relative.dot(ahead) / 2.0, TILLER_SLOW, 1.0)
		torque += clampf(helm, -1.0, 1.0) * TILLER_TURN * way * inertia
	var drift: float = drift_angle(river)
	var bend: float = SWING * smoothstep(SWING_FROM, SWING_FULL, absf(drift)) * hold
	torque -= signf(drift) * bend * inertia
	var active: bool = false
	var useful: float = lerpf(1.0, UPSTREAM, smoothstep(PI * 0.5, PI * 0.75, absf(drift)))
	for seat: int in mini(forces.size(), spec.seat_count):
		var offset: Vector2 = (
			side * float(BoatSpec.seat_side(seat)) * BoatSpec.OAR_REACH
			+ ahead * BoatSpec.seat_along(seat) * 0.4
		)
		var push: float = forces[seat] * spec.oar_force * spec.side_balance(seat)
		if push > 0.0:
			push *= useful
		if braces[seat] > 0.0:
			var flow: float = (point_velocity(offset) - water).dot(ahead)
			push -= flow * BRACE_DRAG * spec.brace_scale * braces[seat]
		if push != 0.0:
			active = true
			var oar_force: Vector2 = ahead * push
			force += oar_force
			torque -= offset.x * oar_force.y - offset.y * oar_force.x
	_idle_ticks = 0 if active else _idle_ticks + 1
	anchored = spec.has_anchor and _idle_ticks > ANCHOR_IDLE_TICKS
	if anchored:
		force -= velocity * ANCHOR_DRAG * mass
	velocity += force / mass * DT
	turn_rate += torque / inertia * DT


func _collide_rocks(river: River, spec: BoatSpec, mass: float, inertia: float) -> void:
	var reach: float = BoatSpec.HALF_LENGTH + HULL_RADIUS + 2.0
	var index: int = river.first_rock_at(position.y - reach)
	var size: float = 1.0 - maxf(squeeze(), ease)
	var touched: bool = squeeze() > 0.0
	var inside: bool = false
	while index < river.rocks.size() and river.rocks[index].y <= position.y + reach:
		var rock: Vector3 = river.rocks[index]
		index += 1
		if broken.has(index - 1):
			continue
		var rock_at: Vector2 = Vector2(rock.x, rock.y)
		for along: float in HULL_OFFSETS:
			var offset: Vector2 = forward() * along
			var apart: Vector2 = position + offset - rock_at
			var distance: float = apart.length()
			inside = inside or HULL_RADIUS + rock.z > distance + 0.02
			var overlap: float = (HULL_RADIUS + rock.z) * size - distance
			if overlap <= 0.0 or distance < 0.001:
				continue
			var normal: Vector2 = apart / distance
			if spec.rams and along > 0.0 and -velocity.dot(normal) > KitRules.RAM_SPEED:
				broken.append(index - 1)
				rammed = index - 1
				velocity *= KitRules.RAM_KEEPS
				break
			touched = true
			touch += normal
			position += normal * overlap
			var bounce: float = ROCK_BOUNCE
			var hurt: float = 1.0
			if spec.has_bumpers and along > 0.0:
				bounce = BUMPER_BOUNCE
				hurt = 0.0
			if is_fended and along > 0.0:
				hurt = 0.0
			_bounce(offset - normal * HULL_RADIUS, normal, bounce, spec, mass, inertia, hurt)
	if not inside:
		ease = move_toward(ease, 0.0, EASE_SETTLE * DT)
	whirl = maxf(whirl - DT, 0.0)
	if not river.floe_gates.is_empty():
		touched = _collide_floes(river, spec, mass, inertia, reach, size) or touched
	if touched and not anchored:
		_pinned_ticks += 1


## Floes push like rocks that move, and a boat that leans on them slides along the ice toward
## the door of its gate. An icebreaker bow cuts through them and ice costs it nothing.
func _collide_floes(
	river: River, spec: BoatSpec, mass: float, inertia: float, reach: float, size: float
) -> bool:
	var touched: bool = false
	var door: float = position.x
	var before: Vector2 = position
	size = minf(size, 1.0 - yielding)
	var floes: PackedVector3Array = river.floes_near(position.y, reach)
	for floe: Vector3 in floes:
		var floe_at: Vector2 = Vector2(floe.x, floe.y)
		for along: float in HULL_OFFSETS:
			if spec.has_icebreaker and along > 0.0:
				continue
			var offset: Vector2 = forward() * along
			var apart: Vector2 = position + offset - floe_at
			var distance: float = apart.length()
			var overlap: float = (HULL_RADIUS + floe.z) * size - distance
			if overlap <= 0.0 or distance < 0.001:
				continue
			touched = true
			floe_hit = true
			var normal: Vector2 = apart / distance
			position += normal * overlap
			var gate: int = river.next_floe_gate(floe.y - 0.1)
			door = river.center_at(floe.y) + river.floe_gates[gate].y
			var moving: Vector2 = Vector2(river.floe_speed(gate, floe.x), 0.0)
			var hurt: float = 0.0 if spec.has_icebreaker or _was_on_floe else FLOE_DAMAGE
			_bounce(
				offset - normal * HULL_RADIUS,
				normal,
				ROCK_BOUNCE,
				spec,
				mass,
				inertia,
				hurt,
				moving
			)
	if touched:
		position = before + (position - before).limit_length(FLOE_PUSH * DT)
		position.x += clampf(door - position.x, -FLOE_FUNNEL * DT, FLOE_FUNNEL * DT)
	_off_floe = 0 if touched else _off_floe + 1
	if lone and _off_floe < FLOE_GRACE:
		yielding = minf(yielding + FLOE_YIELD * DT, FLOE_YIELD_MOST)
	elif floes.is_empty() or not lone:
		yielding = maxf(yielding - FLOE_CLOSE * DT, 0.0)
	return touched


func _collide_banks(river: River, spec: BoatSpec, mass: float, inertia: float) -> void:
	for along: float in HULL_OFFSETS:
		var offset: Vector2 = forward() * along
		var point: Vector2 = position + offset
		var edges: Vector2 = river.edges_at(point)
		var half: float = (edges.y - edges.x) * 0.5 - HULL_RADIUS
		var across: float = point.x - (edges.x + edges.y) * 0.5
		if absf(across) <= half:
			continue
		var normal: Vector2 = Vector2(-signf(across), 0.0)
		touch += normal
		position += normal * (absf(across) - half)
		_bounce(offset - normal * HULL_RADIUS, normal, BANK_BOUNCE, spec, mass, inertia)


## Impulse at a contact point (world offset from the center) along a normal that points
## away from the obstacle. hurt scales the damage, moving is the obstacle's own velocity.
func _bounce(
	offset: Vector2,
	normal: Vector2,
	bounce: float,
	spec: BoatSpec,
	mass: float,
	inertia: float,
	hurt: float = 1.0,
	moving: Vector2 = Vector2.ZERO
) -> void:
	var closing: float = (point_velocity(offset) - moving).dot(normal)
	if closing >= 0.0:
		return
	var arm: float = offset.y * normal.x - offset.x * normal.y
	var impulse: float = -(1.0 + bounce) * closing / (1.0 / mass + arm * arm / inertia)
	velocity += normal * impulse / mass
	# A whirling boat rolls along what it touches instead of stopping there, and breaks less.
	turn_rate += impulse * arm / inertia * (WHIRL_HOLD if whirl > 0.0 else 1.0)
	hurt *= WHIRL_HURT if whirl > 0.0 else 1.0
	if -closing > bump:
		bump = -closing
		bump_point = position + offset
	if hurt > 0.0:
		_damage((-closing - DAMAGE_SPEED) * hurt, spec)


func _damage(excess: float, spec: BoatSpec) -> void:
	if excess > 0.0:
		var lost: float = excess * DAMAGE_PER_SPEED * spec.damage_scale
		damage += lost
		hull = maxf(hull - lost, 0.0)
