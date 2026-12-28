class_name TroubleSim
extends RefCounted
## The troubles of one leg (docs/trouble.md): lets each one begin when it is due, tells it what the
## crew does and keeps the river quiet after it. LegSim steps it once per tick, after the boat has
## moved and before crates and crew do.

## Never more than two, and two only when the dealer means it.
const MOST: int = 2
## Quiet water after each one (ticks).
const QUIET: int = 8 * 30
## A crew that paid with a crate has peace for longer: word gets around that it is generous.
const PEACE: int = 24 * 30
## Nothing begins on the last stretch (m).
const LAST_METERS: float = 40.0
## A place this near is passed by when another trouble still goes on: its owner sleeps.
const TOO_NEAR: float = 16.0
## An oar the kraken broke has this share of its force until the yard.
const BROKEN: float = 0.5

var active: Array[Trouble] = []
## How each kind ended the last time (TroubleRecord.Mood), from the voyage.
var memory: PackedByteArray = PackedByteArray()
## One bit per seat: that oar is broken.
var broken: int = 0
## What came and how it ended: kind * 16 + TroubleRecord.Phase.
var diary: PackedInt32Array = PackedInt32Array()
## Nothing begins and nobody does anything: a stand-in rows (Caretaker).
var is_paused: bool = false

var _rng: SimRng = SimRng.new(1)
var _next: int = 0
var _quiet: int = 0
var _held: PackedInt32Array = PackedInt32Array()


func setup(seed_value: int) -> void:
	_rng = SimRng.new(seed_value)
	memory.resize(TroubleDefs.count())


## The rules of a kind, null for nobody.
static func rules(kind: int) -> Trouble:
	match kind:
		TroubleDefs.Kind.BEAVERS:
			return TroubleBeavers.new()
		TroubleDefs.Kind.GOOSE:
			return TroubleGoose.new()
		TroubleDefs.Kind.TROLL:
			return TroubleTroll.new()
		TroubleDefs.Kind.HADDOCK:
			return TroubleHaddock.new()
		TroubleDefs.Kind.NET:
			return TroubleNet.new()
		TroubleDefs.Kind.KRAKEN:
			return TroubleKraken.new()
		TroubleDefs.Kind.WEDDING:
			return TroubleWedding.new()
		TroubleDefs.Kind.REGATTA:
			return TroubleRegatta.new()
		TroubleDefs.Kind.BELL:
			return TroubleBell.new()
		TroubleDefs.Kind.LUNCH:
			return TroubleLunch.new()
		TroubleDefs.Kind.CUSTOMS:
			return TroubleCustoms.new()
		TroubleDefs.Kind.CATFISH:
			return TroubleCatfish.new()
		TroubleDefs.Kind.VISITOR:
			return TroubleVisitor.new()
	return null


func step(leg: LegSim, inputs: Array[PlayerInput]) -> void:
	if is_paused:
		return
	StageRules.step(leg)
	_deal(leg)
	var hands: Array[CrateState] = _hands(leg)
	for trouble: Trouble in active:
		if not trouble.now.is_over():
			_tell(leg, trouble, inputs, hands)
		trouble.step(leg)
		if trouble.now.is_over() and not trouble.is_noted:
			_note(leg, trouble)
	for index: int in range(active.size() - 1, -1, -1):
		if active[index].is_gone():
			active.remove_at(index)
	_remember_hands(leg)
	leg.crew.taken_seats = _taken(leg.oars.size())


## True while somebody wants something from the crew.
func is_busy() -> bool:
	for trouble: Trouble in active:
		if not trouble.now.is_over():
			return true
	return false


## The first trouble of a kind that goes on, null for none.
func find(kind: int) -> Trouble:
	for trouble: Trouble in active:
		if trouble.now.kind == kind and not trouble.now.is_over():
			return trouble
	return null


## What a seat's oar does because of a trouble, see Trouble.oar.
func oar(seat: int) -> float:
	for trouble: Trouble in active:
		var driven: float = trouble.oar(seat)
		if driven != Trouble.FREE:
			return driven
	return Trouble.FREE


## Alone in a net only the ducks could pull it tight, so they lift their blades, and nobody moves an
## oar under the eye of the customs or beside a bear that sleeps.
func keeps_ducks_still(leg: LegSim) -> bool:
	var customs: Trouble = find(TroubleDefs.Kind.CUSTOMS)
	if customs != null and customs.now.phase == TroubleRecord.Phase.BUSY:
		return true
	var visitor: TroubleVisitor = find(TroubleDefs.Kind.VISITOR) as TroubleVisitor
	if visitor != null and visitor.now.phase == TroubleRecord.Phase.HERE:
		if visitor.want() == VisitorDefs.Want.OARS_UP:
			return true
	return leg.is_lone() and find(TroubleDefs.Kind.NET) != null


## The share of its force a stroke at this seat has.
func strength(seat: int) -> float:
	for trouble: Trouble in active:
		if trouble.is_gripped(seat):
			return 0.0
	return BROKEN if broken & (1 << seat) else 1.0


func records() -> Array[TroubleRecord]:
	var list: Array[TroubleRecord] = []
	for trouble: Trouble in active:
		list.append(trouble.now.copy())
	return list


## Goes on from a picture: a guest took the helm.
func adopt(leg: LegSim, list: Array[TroubleRecord], broken_oars: int) -> void:
	broken = broken_oars & 15
	active.clear()
	_next = 0
	var places: PackedVector4Array = leg.river.troubles
	while _next < places.size() and places[_next].z <= leg.boat.position.y + _ahead(places[_next]):
		_next += 1
	for record: TroubleRecord in list:
		var trouble: Trouble = rules(record.kind)
		if trouble == null or active.size() >= MOST:
			continue
		trouble.adopt(leg, record, _rng)
		active.append(trouble)
	_quiet = QUIET / 2
	_remember_hands(leg)


static func _ahead(place: Vector4) -> float:
	return TroubleDefs.AHEAD[TroubleDefs.clamp_kind(roundi(place.x))]


func _deal(leg: LegSim) -> void:
	_quiet = maxi(_quiet - 1, 0)
	if _next >= leg.river.troubles.size() or leg.deeds.hanging:
		return
	var due: Vector4 = leg.river.troubles[_next]
	var y: float = leg.boat.position.y
	if y < due.z - _ahead(due):
		return
	var kind: int = TroubleDefs.clamp_kind(roundi(due.x))
	if TroubleDefs.is_big(kind):
		_next += 1
		start(leg, due)
		return
	var is_meant: bool = due.w > 0.5 and not leg.is_lone()
	# Nobody stretches a rope behind a boat that has passed.
	if kind == TroubleDefs.Kind.VISITOR and active.size() < MOST and y < due.z - TOO_NEAR:
		# Whoever is only passing by does not wait for the others.
		_next += 1
		start(leg, due)
		return
	var is_passed: bool = TroubleDefs.HAS_PLACE[kind] == 1 and y > due.z - BoatSpec.HALF_LENGTH
	if is_passed or y > leg.river.finish_y() - LAST_METERS or (due.w > 0.5 and leg.is_lone()):
		_next += 1
		return
	var is_free: bool = not _is_taken_up() and _quiet == 0
	if not is_free and not (is_meant and active.size() < MOST):
		if TroubleDefs.HAS_PLACE[kind] == 1 and y > due.z - TOO_NEAR:
			_next += 1
		return
	_next += 1
	start(leg, due)


## Somebody has the crew to himself. The bell waits between two doors, others may come then.
func _is_taken_up() -> bool:
	for trouble: Trouble in active:
		var is_bell: bool = trouble.now.kind == TroubleDefs.Kind.BELL
		if not is_bell or trouble.now.phase != TroubleRecord.Phase.COMING:
			return true
	return false


## Lets one begin now. Also for tools and tests.
func start(leg: LegSim, place: Vector4) -> Trouble:
	var kind: int = TroubleDefs.clamp_kind(roundi(place.x))
	var trouble: Trouble = rules(kind)
	if trouble == null:
		return null
	trouble.begin(leg, place, memory[kind], _rng)
	active.append(trouble)
	return trouble


## A crate somebody threw came down in the water. The brothers have to be hit, all others take what
## they get. True when it was meant for somebody.
func hit(leg: LegSim, crate: CrateState, slot: int) -> bool:
	for trouble: Trouble in active:
		if trouble.now.is_over():
			continue
		var is_tub: bool = trouble.now.kind in [TroubleDefs.Kind.HADDOCK, TroubleDefs.Kind.REGATTA]
		if is_tub and crate.position.distance_to(trouble.now.place) > ThrowSim.TUB_REACH:
			continue
		trouble.fed(leg, crate, slot)
		return trouble.now.is_over()
	return false


func _note(leg: LegSim, trouble: Trouble) -> void:
	leg.kits.has_paid = false
	trouble.is_noted = true
	var is_paid: bool = trouble.now.goods >= 0 and trouble.now.phase == TroubleRecord.Phase.PLEASED
	_quiet = PEACE if is_paid else QUIET
	var phase: int = trouble.now.phase
	diary.append(trouble.now.kind * 16 + phase)
	memory[trouble.now.kind] = 1 + phase - TroubleRecord.Phase.BEATEN


func _tell(
	leg: LegSim, trouble: Trouble, inputs: Array[PlayerInput], hands: Array[CrateState]
) -> void:
	# A copy: what a trouble tells about itself is no news to it.
	for event: SimEvent in leg.events.duplicate() as Array[SimEvent]:
		match event.type:
			SimEvent.Type.HONK:
				trouble.honked(leg, event.who)
			SimEvent.Type.STROKE:
				trouble.stroked(leg, event.who, event.value > 0.0)
			SimEvent.Type.SYNC:
				trouble.synced(leg, event.who)
	if leg.boat.landing > 0.0:
		trouble.landed(leg)
	for slot: int in hands.size():
		var crate: CrateState = hands[slot]
		if crate == null or trouble.now.is_over():
			continue
		if crate.zone == CrateState.Zone.WATER:
			var may_haggle: bool = trouble.now.phase == TroubleRecord.Phase.HERE
			may_haggle = may_haggle and not TroubleDefs.is_big(trouble.now.kind)
			may_haggle = may_haggle and trouble.now.kind != TroubleDefs.Kind.VISITOR
			if may_haggle and leg.kits.wants_more(leg, crate):
				continue
			trouble.fed(leg, crate, slot)
		elif crate.zone == CrateState.Zone.DECK:
			trouble.placed(leg, crate, slot)
	for member: CrewMember in leg.crew.members:
		var input: PlayerInput = inputs[member.slot]
		if member.state != CrewMember.State.STANDING or member.held >= 0 or member.stun > 0:
			continue
		if input.grab != member.last_grab and not trouble.now.is_over():
			if trouble.grabbed(leg, member):
				member.last_grab = input.grab


## Per player the crate that left the hands since the last tick, null for none.
func _hands(leg: LegSim) -> Array[CrateState]:
	var gone: Array[CrateState] = []
	for member: CrewMember in leg.crew.members:
		var before: int = _held[member.slot] if member.slot < _held.size() else -1
		var is_let_go: bool = before >= 0 and before < leg.cargo.crates.size() and member.held < 0
		if is_let_go and member.state == CrewMember.State.STANDING:
			gone.append(leg.cargo.crates[before])
		else:
			gone.append(null)
	return gone


func _remember_hands(leg: LegSim) -> void:
	_held.resize(leg.crew.members.size())
	for member: CrewMember in leg.crew.members:
		_held[member.slot] = member.held


func _taken(seats: int) -> int:
	var bits: int = 0
	for trouble: Trouble in active:
		for seat: int in seats:
			if Trouble.is_taken(trouble.now, seat):
				bits |= 1 << seat
	return bits
