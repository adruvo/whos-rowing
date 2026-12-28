class_name TroublePilot
extends RefCounted
## What an AutoPilot does about trouble on the river. WELL: one of the crew does the job of the
## hands, another one the job of the voice, the rest row on. WITH_CRATES: somebody throws a crate
## over the rail. NEVER: they row as if nobody was there, to measure what trouble costs.

enum Answer { WELL, WITH_CRATES, NEVER }

## Ticks until somebody has understood what goes on, and until a hand follows the eye.
const WITS: int = 24
const REACTION: int = 9
const HONK_PAUSE: int = 24
const CLOSE: float = 0.22
## One stroke with the rest after it, against a pull.
const STROKE: int = 30

var answer: Answer = Answer.WELL
var slot: int = 0

var _input: PlayerInput
var _seen: int = 0
var _phase: int = -1
var _pause: int = 0
var _late: int = 0
var _heading: float = 0.0


func _init(new_slot: int, new_input: PlayerInput) -> void:
	slot = new_slot
	_input = new_input


## True when this one is busy with somebody and does not row now.
func act(leg: LegSim, me: CrewMember) -> bool:
	_pause = maxi(_pause - 1, 0)
	_heading = leg.boat.heading
	if answer == Answer.NEVER or leg.phase != LegSim.Phase.RIVER:
		return false
	for trouble: Trouble in leg.troubles.active:
		var now: TroubleRecord = trouble.now
		if now.is_over() or now.phase == TroubleRecord.Phase.COMING:
			continue
		var key: int = now.kind * 8 + now.phase
		if now.kind == TroubleDefs.Kind.LUNCH:
			key += (now.goods + 1) * 256
		_seen = _seen + 1 if key == _phase else 0
		_phase = key
		if _seen < WITS + slot * 7:
			return false
		if answer == Answer.WITH_CRATES:
			if now.phase == TroubleRecord.Phase.HERE:
				return _buy_off(leg, me, now)
			return false
		return _answer(leg, me, now)
	_phase = -1
	return false


func _answer(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	match now.kind:
		TroubleDefs.Kind.BEAVERS:
			return _beavers(leg, me, now)
		TroubleDefs.Kind.GOOSE:
			return _goose(leg, me, now)
		TroubleDefs.Kind.TROLL:
			return _sing(leg, now)
		TroubleDefs.Kind.HADDOCK:
			if now.phase == TroubleRecord.Phase.HERE and now.goods >= 0:
				var at: Vector2 = leg.cargo.crates[now.goods].position
				return _doer(leg, at) == slot and _reach(me, at, 1.1, true)
		TroubleDefs.Kind.NET:
			return _net(leg, me, now)
		TroubleDefs.Kind.KRAKEN:
			return _pull_together(leg, me, now)
	return _answer_big(leg, me, now)


func _answer_big(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	if now.kind == TroubleDefs.Kind.VISITOR:
		return _greet(leg, me, now)
	if now.kind == TroubleDefs.Kind.CUSTOMS:
		# Nobody moves while he looks.
		return now.phase == TroubleRecord.Phase.BUSY
	if now.kind == TroubleDefs.Kind.CATFISH:
		return me.state == CrewMember.State.SEATED and _row_against(leg, me, now)
	var is_song: bool = now.kind == TroubleDefs.Kind.WEDDING
	if now.kind == TroubleDefs.Kind.LUNCH:
		return now.goods < 0 or _serve(leg, me, now)
	return is_song and now.phase == TroubleRecord.Phase.BUSY and _sing(leg, now)


## What a visitor of the open river wants, but nothing out of the cargo.
func _greet(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	match VisitorDefs.want(now.count):
		VisitorDefs.Want.HONK, VisitorDefs.Want.ALL:
			_honk()
		VisitorDefs.Want.OARS_UP:
			return true
		VisitorDefs.Want.HANDS:
			var local: Vector2 = leg.boat.to_local(now.place)
			var rail: Vector2 = Vector2(signf(local.x) * 0.9, clampf(local.y, -1.5, 1.5))
			if _doer(leg, rail) == slot:
				return _reach(me, rail, 0.35, absf(local.x) < TroubleVisitor.REACH.x)
	return false


## Only the oars of the side he pulls to.
func _row_against(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	var side: int = TroubleCatfish.pull_of(now)
	if DoubleOar.is_double(leg, me.seat):
		_input.move.x = -float(side)
	elif BoatSpec.seat_side(me.seat) != side:
		return true
	_input.row = 1.0 if leg.tick % STROKE <= OarSim.PULL_TICKS else 0.0
	return true


## Who does the job of the hands: somebody on their feet first, then whoever sits nearest.
static func _doer(leg: LegSim, spot: Vector2) -> int:
	var best: int = -1
	var least: float = INF
	for member: CrewMember in leg.crew.members:
		if member.state == CrewMember.State.AWAY or member.state == CrewMember.State.SWIMMING:
			continue
		var cost: float = member.position.distance_to(spot) + 0.01 * float(member.slot)
		cost += 0.0 if member.state == CrewMember.State.STANDING else 6.0
		if cost < least:
			least = cost
			best = member.slot
	return best


## The voice: the first of the others, alone the same one.
static func _caller(leg: LegSim, doer: int) -> int:
	for one: int in Trouble.people(leg):
		if one != doer:
			return one
	return doer


func _beavers(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	var doer: int = _doer(leg, now.place)
	var hands: CrewMember = leg.crew.members[doer] if doer >= 0 else me
	var at: Vector2 = _nearest_beaver(now, hands.position)
	var is_there: bool = hands.position.distance_to(at) < TroubleBeavers.REACH * 0.8
	var is_awake: bool = roundi(now.way) == TroubleBeavers.Ears.OPEN
	var is_hushed: bool = StageDefs.rule(leg.river.stage) == StageDefs.Rule.HUSH
	if is_there and is_awake and _caller(leg, doer) == slot and not is_hushed:
		_honk()
	if doer != slot:
		return false
	return _reach(me, at, TroubleBeavers.REACH * 0.75, not is_awake)


static func _nearest_beaver(now: TroubleRecord, from: Vector2) -> Vector2:
	var best: Vector2 = now.place
	var least: float = INF
	for index: int in TroubleBeavers.SPOTS.size():
		var at: Vector2 = TroubleBeavers.spot(now, index)
		if now.count & (1 << index) and at.distance_to(from) < least:
			least = at.distance_to(from)
			best = at
	return best


func _goose(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	var doer: int = _doer(leg, now.place)
	var caller: int = _caller(leg, doer)
	var is_hushed: bool = StageDefs.rule(leg.river.stage) == StageDefs.Rule.HUSH
	if caller == slot and doer != slot and not is_hushed:
		_honk()
	if doer != slot:
		return false
	var face: Vector2 = Vector2(sin(now.way), cos(now.way))
	if caller != doer:
		face = (leg.crew.members[caller].position - now.place).normalized()
	var spot: Vector2 = now.place
	var most: float = -INF
	for part: int in 16:
		var way: Vector2 = Vector2.UP.rotated(TAU * float(part) / 16.0)
		var at: Vector2 = now.place + way * 1.25
		if absf(at.x) > CrewSim.DECK_X - 0.2 or absf(at.y) > CrewSim.DECK_Y - 0.2:
			continue
		var worth: float = absf(way.angle_to(face)) - at.distance_to(me.position) * 0.1
		if worth > most:
			most = worth
			spot = at
	var to: Vector2 = me.position - now.place
	var off: float = absf(wrapf(atan2(to.x, to.y) - now.way, -PI, PI))
	var is_behind: bool = off > TroubleGoose.BEHIND + 0.05 and to.length() < TroubleGoose.REACH
	if is_behind:
		return _reach(me, me.position, 1.0, true)
	return _reach(me, spot, 0.3, false)


## The one he points at, and all of them at the end. Nobody rows meanwhile.
func _sing(leg: LegSim, now: TroubleRecord) -> bool:
	if now.who == slot or now.who == TroubleTroll.ALL:
		_late += 1
		if _late == REACTION + slot * 2:
			_input.press_honk()
	else:
		_late = 0
	return leg.troubles.find(TroubleDefs.Kind.GOOSE) == null


func _net(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	if _doer(leg, TroubleNet.BOW) == slot:
		var is_loose: bool = now.progress < TroubleNet.LOOSE * 0.8
		return _reach(me, TroubleNet.BOW - Vector2(0.0, 0.9), 0.5, is_loose)
	if me.state != CrewMember.State.SEATED:
		return false
	var beat: int = leg.tick % AutoPilot.BEAT
	if now.progress > TroubleNet.LOOSE * 0.6 and beat < OarSim.PULL_TICKS:
		_input.back = 1.0
	return true


## The one she holds and the one across from it pull on the same beat, the others row on.
func _pull_together(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	var across: int = now.who ^ 1
	if me.state != CrewMember.State.SEATED or not me.seat in [now.who, across]:
		return false
	if leg.tick % AutoPilot.BEAT < OarSim.PULL_TICKS:
		_input.row = 1.0
	return true


## The other way: whoever is nearest takes a crate and throws it.
func _buy_off(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	if _doer(leg, Vector2.ZERO) != slot:
		return now.kind == TroubleDefs.Kind.TROLL
	return _throw(leg, me, now, null)


## The crate she wants, brought by whoever is nearest to it. The others rest on their oars.
func _serve(leg: LegSim, me: CrewMember, now: TroubleRecord) -> bool:
	var crate: CrateState = leg.cargo.crates[now.goods]
	var doer: int = crate.holder if crate.holder >= 0 else _doer(leg, crate.position)
	if doer != slot:
		return me.held < 0
	return _throw(leg, me, now, crate)


## Takes that crate, null for the nearest, and throws it over the rail.
func _throw(leg: LegSim, me: CrewMember, now: TroubleRecord, wanted: CrateState) -> bool:
	if me.held < 0:
		var crate: CrateState = wanted
		if crate == null:
			crate = leg.cargo.nearest(CrateState.Zone.DECK, me.position, 100.0)
		if crate == null or leg.cargo.aboard_count() <= 1:
			return false
		return _reach(me, crate.position, 0.9, true)
	if now.kind == TroubleDefs.Kind.GOOSE:
		var nest: Vector2 = now.place * Vector2(0.2, 0.55)
		if _walk(me, nest, 0.3):
			_grab()
		return true
	var side: float = signf(me.position.x + 0.01)
	if not _walk(me, Vector2(side * 1.05, me.position.y), 0.2):
		return true
	if me.facing_vector().x * side > 0.7:
		_grab()
	else:
		_go(Vector2(side * 0.12, 0.0))
	return true


## Off the seat, there, and grab when it is time. True: this one is busy.
func _reach(me: CrewMember, spot: Vector2, near: float, is_time: bool) -> bool:
	if me.state == CrewMember.State.SEATED:
		if _pause == 0:
			_input.press_interact()
			_pause = 6
		return true
	if me.state != CrewMember.State.STANDING:
		return false
	var way: Vector2 = spot - me.position
	if way.length() > near:
		_go(way)
	elif is_time:
		_grab()
	return true


func _walk(me: CrewMember, spot: Vector2, near: float) -> bool:
	if me.state != CrewMember.State.STANDING:
		return false
	var way: Vector2 = spot - me.position
	if way.length() <= near:
		return true
	_go(way)
	return false


## way: in boat axes. The keys are directions of the screen.
func _go(way: Vector2) -> void:
	var world: Vector2 = way.rotated(-_heading)
	var go: Vector2 = world.normalized() if world.length() > 0.4 else world * 2.0
	_input.move = Vector2(go.x, -go.y)


func _grab() -> void:
	if _pause == 0:
		_input.press_grab()
		_pause = REACTION


func _honk() -> void:
	if _pause == 0:
		_input.press_honk()
		_pause = HONK_PAUSE
