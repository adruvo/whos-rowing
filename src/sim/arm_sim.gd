class_name ArmSim
extends RefCounted
## What the arms of an island want from the crew (docs/forks.md): the choice before it, the signpost
## in the middle, the sleeping miller, the dark, and the brothers in their creek. LegSim steps it
## once per tick after the boat has moved.

## A call for left or right counts for the choice this long (ticks).
const CALL_COUNTS: int = 12 * 30
## A boat this far (m) from the middle has made up its mind.
const LEANS: float = 1.8
## The gate: everybody honks within so many ticks, it opens, and shuts again.
const CHORUS: int = 50
## The miller likes a cheerful crew (coins).
const MILLER_TIP: int = 14
## How far into the creek the Haddocks notice (m).
const BROTHERS: float = 24.0
const OPEN_TICKS: int = 190
const GATE_SPEED: float = 0.06
## The miller hears the crew from here on (m before the gate).
const EARSHOT: float = 24.0
## He wakes by himself when a boat has knocked at his gate for so long.
const PATIENCE: int = 14 * 30
const PASS: float = 0.55
## Slower than this the bow leans on the gate without a sound (m/s).
const KNOCK: float = 1.6
## Fallen signs: the first bit of packed().
const SIGN: int = 64
const AWAKE: int = 32
const SIGN_REACH: float = 2.6

## 0 shut, 1 open.
var gate: float = 0.0
## Ticks the miller stays awake.
var awake: int = 0
## One bit per island whose signpost lies in the water.
var fallen: int = 0
## What was chosen, for tools: RiverFork.Arm per island.
var taken: PackedInt32Array = PackedInt32Array()

var _honked: PackedInt32Array = PackedInt32Array()
var _knocks: int = 0
var _is_paid: bool = false
var _is_tipped: bool = false
var _inside: RiverFork = null


func step(leg: LegSim) -> void:
	var river: River = leg.river
	if river.forks.is_empty():
		return
	river.notice(leg.boat.position)
	_choose(leg)
	var at: Vector2 = leg.boat.position
	var bow: Vector2 = at + leg.boat.forward() * BoatSpec.HALF_LENGTH
	var fork: RiverFork = river.fork_at(at.y)
	if fork != _inside:
		_inside = fork
		if fork != null:
			_enter(leg, fork)
	_signpost(leg, bow)
	if fork != null and fork.arm(river.side) == RiverFork.Arm.MILL:
		_mill(leg, fork, bow)
	elif fork != null and fork.arm(river.side) == RiverFork.Arm.CREEK:
		_brothers(leg)


## The lane goes where somebody called, else where the boat leans to.
func _choose(leg: LegSim) -> void:
	var river: River = leg.river
	if river.side != 0:
		return
	var fork: RiverFork = river.fork_ahead(leg.boat.position.y, RiverFork.READ)
	if fork == null:
		return
	var is_order: bool = leg.last_call in [CallDefs.Call.LEFT, CallDefs.Call.RIGHT]
	if is_order and leg.last_call_tick > 0 and leg.tick - leg.last_call_tick < CALL_COUNTS:
		river.wish = -1 if leg.last_call == CallDefs.Call.LEFT else 1
		return
	var out: float = leg.boat.position.x - river.center_at(leg.boat.position.y)
	if absf(out) > LEANS:
		river.wish = -1 if out < 0.0 else 1


func _enter(leg: LegSim, fork: RiverFork) -> void:
	var side: int = leg.river.side_at(leg.boat.position)
	var kind: RiverFork.Arm = fork.arm(side)
	taken.append(kind)
	gate = 0.0
	awake = 0
	_knocks = 0
	_is_paid = false
	_is_tipped = false
	leg.events.append(SimEvent.create(SimEvent.Type.ARM, kind, float(side), leg.boat.position))


## The crates in the creek are theirs: they come up from behind along the bank, the island side is
## too narrow for a tub.
func _brothers(leg: LegSim) -> void:
	var y: float = leg.boat.position.y
	var here: float = _inside.start + BROTHERS
	if y < here or y - leg.boat.velocity.y * BoatSim.DT * 2.0 > here:
		return
	if leg.troubles.is_busy():
		return
	var twist: int = TroubleRecord.OTHER_SIDE if leg.river.side > 0 else 0
	leg.troubles.start(leg, Vector4(float(TroubleDefs.Kind.HADDOCK), float(twist), y, 0.0))


## The bow in the bar of sand: the post comes down.
func _signpost(leg: LegSim, bow: Vector2) -> void:
	if leg.boat.bump <= 0.0:
		return
	for index: int in leg.river.forks.size():
		var tip: Vector2 = ForkGen.tip_of(leg.river, leg.river.forks[index])
		if fallen & (1 << index) != 0 or bow.distance_to(tip) > SIGN_REACH:
			continue
		fallen |= 1 << index
		leg.events.append(SimEvent.create(SimEvent.Type.SIGNPOST, index, leg.boat.bump, tip))


## The gate stands across the arm until everybody has shouted in the same moment.
func _mill(leg: LegSim, fork: RiverFork, bow: Vector2) -> void:
	var y: float = fork.gate_y()
	var boat: BoatSim = leg.boat
	var stern: float = boat.position.y - BoatSpec.HALF_LENGTH
	var is_under: bool = bow.y > y - 0.4 and stern < y + 0.4
	awake = maxi(awake - 1, 0)
	if awake == 0 and bow.y < y and y - bow.y < EARSHOT and _is_chorus(leg):
		_wake(leg, y, 1.0)
	var is_knocking: bool = bow.y > y - 2.5 and bow.y < y + 0.4
	_knocks += 1 if is_knocking and awake == 0 else 0
	if _knocks > PATIENCE:
		_knocks = 0
		_wake(leg, y, 0.0)
		_is_paid = true
	gate = move_toward(gate, 1.0 if awake > 0 or is_under and gate > PASS else 0.0, GATE_SPEED)
	if is_under and gate < PASS and boat.position.y < y:
		boat.position.y -= bow.y - (y - 0.4)
		if boat.velocity.y > KNOCK:
			boat.bump = maxf(boat.bump, boat.velocity.y)
			boat.bump_point = bow
			boat.velocity.y *= -0.25
		boat.velocity.y = minf(boat.velocity.y, 0.0)
	elif is_under and not _is_paid and boat.position.y > y - 1.0:
		_is_paid = true
		_pay(leg)


func _wake(leg: LegSim, y: float, value: float) -> void:
	awake = OPEN_TICKS
	if value > 0.5 and not _is_tipped:
		_is_tipped = true
		leg.mail.earned += MILLER_TIP
	leg.events.append(
		SimEvent.create(SimEvent.Type.MILLER, -1, value, Vector2(leg.boat.position.x, y))
	)


## Everybody who is here honked within a moment. The ducks do not count, they never stop.
func _is_chorus(leg: LegSim) -> bool:
	_honked.resize(leg.crew.members.size())
	for event: SimEvent in leg.events:
		if event.type == SimEvent.Type.HONK and event.who >= 0 and event.who < _honked.size():
			_honked[event.who] = leg.tick
	for member: CrewMember in leg.crew.members:
		if member.state == CrewMember.State.AWAY:
			continue
		if _honked[member.slot] == 0 or leg.tick - _honked[member.slot] > CHORUS:
			return false
	return true


## A sack comes down the chute, aboard if there is room.
func _pay(leg: LegSim) -> void:
	for crate: CrateState in leg.cargo.crates:
		if crate.zone == CrateState.Zone.MOORED and crate.arm == RiverFork.Arm.MILL:
			if absf(crate.position.y - leg.boat.position.y) < 16.0:
				leg.throws.from_chute(leg, crate)
				return


## True when nobody in the boat sees a thing: in the cave, and nobody holds the lantern.
static func is_blind(leg: LegSim) -> bool:
	return leg.river.is_dark(leg.boat.position) and not leg.crew.someone_at_bow()


func packed() -> int:
	return clampi(roundi(gate * 15.0), 0, 15) | (AWAKE if awake > 0 else 0) | ((fallen & 3) * SIGN)


static func gate_in(bits: int) -> float:
	return float(bits & 15) / 15.0


static func is_awake_in(bits: int) -> bool:
	return bits & AWAKE != 0


static func is_fallen_in(bits: int, fork: int) -> bool:
	return bits & (SIGN << fork) != 0


## Goes on from a picture.
func adopt(leg: LegSim, bits: int) -> void:
	gate = ArmSim.gate_in(bits)
	awake = OPEN_TICKS / 2 if ArmSim.is_awake_in(bits) else 0
	fallen = bits / SIGN & 3
	_inside = leg.river.fork_at(leg.boat.position.y)
