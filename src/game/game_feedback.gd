class_name GameFeedback
extends RefCounted
## Turns sim events into sound, splashes, jolts and pop texts. No rules here: dropping an
## event only loses feedback.

## A run of this many strokes in sync makes the crew cheer, and every further one again.
const CHEER_STREAK: int = 5
## The oars of the others are quieter than the own one.
const OTHERS_DB: float = -5.0
const SLIP_KEYS: Array[String] = [
	"", "POP_SLIP_EARLY", "POP_SLIP_LATE", "POP_SLIP_MISSED", "POP_SLIP_BACK"
]
## Words for the same mishap take turns, so the tenth knock is still worth reading.
const OUCH_KEYS: Array[String] = ["POP_OUCH", "POP_OUCH_B", "POP_OUCH_C"]
const SPLASH_KEYS: Array[String] = ["POP_SPLASH", "POP_SPLASH_B", "POP_SPLASH_C"]
const CLOSE_KEYS: Array[String] = ["POP_CLOSE", "POP_CLOSE_B", "POP_CLOSE_C"]
const OVERBOARD_KEYS: Array[String] = ["POP_OVERBOARD", "POP_OVERBOARD_B"]

## The same small thing is put in words at most this often.
const SAY_AGAIN_MSEC: int = 6000

var world: WorldView
var hud: Hud
var calls: CrewCalls
## Takes pictures for the river court.
var booth: PhotoBooth
var my_slot: int = 0
## What this leg is called (LegWonders.name_key).
var leg_key: String = ""
## Names of the crew by slot. With two or more a mishap names who did it.
var names: PackedStringArray = PackedStringArray()
## Set when the leg ended on screen (arrived or sunk): the game holds the panel a moment.
var arrived: bool = false

## When each small thing was last put in words (ms).
var _said: Dictionary[String, int] = {}
var _turns: Dictionary[String, int] = {}
var _gone: int = 0
var _gone_at: int = -100000
var _near: NearMiss = NearMiss.new()
## Waterfalls have a show of their own, told by what is on the screen instead of by events.
var _falls: FallFeedback
var _pranks: PrankFeedback


func _init(new_world: WorldView, new_hud: Hud) -> void:
	world = new_world
	hud = new_hud
	if world != null:
		world.cargo.splashed.connect(_on_crate_splashed)
		if hud != null:
			_falls = FallFeedback.new(world, hud)
			_pranks = PrankFeedback.new(world, hud)


## Takes pictures for the river court, and shows those of a prank at once.
func watch_booth(new_booth: PhotoBooth) -> void:
	booth = new_booth
	booth.developed.connect(
		func(incident: Incident, picture: Texture2D) -> void:
			_pranks.develop(incident, picture, names)
	)


func _prank(event: SimEvent) -> bool:
	return _pranks != null and _pranks.handle(event)


func _on_crate_splashed(at: Vector2) -> void:
	Audio.play_sfx(&"splash_mid", 0.15)
	world.splash(at, 1.1)


## A rock missed by a hand: everybody ducks away from it, stares and laughs. True when it happens.
func watch(river: River, snapshot: LegSnapshot, delta: float) -> bool:
	var rock: Vector2 = _near.watch(river, snapshot, delta)
	if rock == Vector2.INF:
		return false
	Audio.play_sfx(&"swish", 0.1)
	var side: float = 6.0 * signf(rock.x - snapshot.boat_position.x)
	var at: Vector3 = world.boat_root.global_position + Vector3(side, 0.0, 0.0)
	for model: CharacterModel in world.everyone():
		model.flinch(at)
	world.cargo.jolt(0.2)
	world.splash(rock.lerp(snapshot.boat_position, 0.6), 0.7)
	hud.pop(hud.tr(next_key(CLOSE_KEYS)), world.project(rock, 1.6), Color("fff1d0"), "close")
	return true


func _squash_crew(amount: float) -> void:
	for model: CharacterModel in world.everyone():
		model.squash(amount)


func handle(event: SimEvent, snapshot: LegSnapshot) -> void:
	var at: Vector2 = world.project(event.position)
	if booth != null:
		booth.see(event, snapshot)
	match event.type:
		SimEvent.Type.STROKE:
			_stroke(event)
		SimEvent.Type.SYNC:
			Audio.play_sfx(&"sync", 0.04)
			_in_sync(roundi(event.value), snapshot)
		SimEvent.Type.SLIP:
			_slip(event)
		SimEvent.Type.CRAB:
			Audio.play_sfx(&"crab", 0.1)
			world.fumble(event.who)
			if _is_worth_saying("crab%d" % event.who):
				var whose: int = _rower(snapshot, event.who)
				hud.pop(_blame(hud.tr("POP_CRAB"), whose), at, Palette.CORAL, "slip")
		SimEvent.Type.BUMP:
			_bump(event)
		SimEvent.Type.CRATE_OVERBOARD:
			Audio.play_sfx(&"boing", 0.2)
			hud.pop(_farewell(snapshot, event.who), at, Palette.CORAL, "gone")
		SimEvent.Type.CRATE_LOST:
			Audio.play_sfx(&"deny")
			hud.pop(_crate_text(snapshot, event.who, "POP_LOST"), at, Palette.negative())
		SimEvent.Type.CRATE_DROP:
			Audio.play_sfx(&"place", 0.2)
			world.squash_crate(event.who)
		SimEvent.Type.CRATE_CRACK:
			Audio.play_sfx(&"crack", 0.1)
			world.squash_crate(event.who)
			hud.pop(hud.tr("POP_CRACK"), at, Palette.CORAL)
		SimEvent.Type.BAIL, SimEvent.Type.QUACK, SimEvent.Type.WISP, SimEvent.Type.RELIEF:
			_helpers(event)
		SimEvent.Type.TIP:
			Audio.play_sfx(&"splash_big", 0.1)
			Audio.play_sfx(&"scream", 0.1)
			world.add_jolt(0.7)
			world.camera.nudge(0.7)
			_squash_crew(0.8)
			world.wobble_crew(1.0)
			hud.pop(hud.tr("POP_TIP"), world.project(snapshot.boat_position, 3.0), Palette.CORAL)
		SimEvent.Type.SHOVE, SimEvent.Type.DUCKLING, SimEvent.Type.DUCKLING_LOST, SimEvent.Type.DUCK_LOAD:
			_river_help(event, at)
		SimEvent.Type.HOIST:
			_river_help(event, at)
		SimEvent.Type.FLOE:
			Audio.play_sfx(&"crack", 0.2)
		_:
			var is_told: bool = DeedFeedback.handle(event, world, hud, snapshot.boat_position)
			is_told = is_told or _prank(event)
			is_told = is_told or TroubleFeedback.handle(event, world, hud, _blame)
			is_told = is_told or KitFeedback.handle(event, world, hud)
			is_told = is_told or ForkFeedback.handle(event, world, hud, _blame)
			if not is_told and not _special_crate(event, at):
				_crew(event, at, snapshot)


## Rowing together is heard and seen in the meter with every stroke. In words only when it begins
## and at every fifth stroke: with a line for each of them nobody read any.
func _in_sync(streak: int, snapshot: LegSnapshot) -> void:
	var round_number: bool = streak >= CHEER_STREAK and streak % CHEER_STREAK == 0
	if round_number:
		world.cheer(1.1)
		Audio.play_sfx(&"hooray", 0.05)
	elif streak > 1 or not _is_worth_saying("sync"):
		return
	var text: String = hud.tr("POP_SYNC")
	if streak > 1:
		text += " x%d" % streak
	hud.pop(text, world.project(snapshot.boat_position, 3.0), Palette.ACCENT, "sync")


## False when the same was said a moment ago: the sound and the faces tell it every time.
func _is_worth_saying(what: String) -> bool:
	var now: int = Time.get_ticks_msec()
	if _said.has(what) and now - _said[what] < SAY_AGAIN_MSEC:
		return false
	_said[what] = now
	return true


## The own stroke is heard and felt first, on the very frame the button goes down: a hit in the
## wood, the blade in the water, the boat that jumps under it. The others stay behind it.
func _stroke(event: SimEvent) -> void:
	var own: bool = event.who == my_slot
	var forward: bool = event.value > 0.0
	var low: float = 0.0 if own else OTHERS_DB
	if own:
		Audio.own_stroke()
		hud.kick_ring()
	Audio.play_sfx(&"dip" if forward else &"dip_back", 0.14, low)
	Audio.play_sfx(&"creak_a" if event.who % 2 == 0 else &"creak_b", 0.16, low)
	Audio.stroke(event.who % 2)
	world.stroke(event.who, forward, own)


## Off the bank again, a duckling that comes along, a duck that loads at the dock.
func _river_help(event: SimEvent, at: Vector2) -> void:
	match event.type:
		SimEvent.Type.SHOVE:
			Audio.play_sfx(&"creak_a", 0.1)
			Audio.play_sfx(&"splash_mid", 0.15)
			world.shove(event.who, event.value)
			hud.pop(_blame(hud.tr("POP_SHOVE"), event.who), at, Palette.positive(), "slip")
		SimEvent.Type.DUCKLING:
			Audio.play_sfx(&"peep", 0.08)
			Audio.play_sfx(&"coin", 0.08)
			var text: String = hud.tr("POP_DUCKLING").format({"count": roundi(event.value)})
			hud.pop(text, at, Palette.ACCENT, "duckling")
			world.cheer(0.8)
		SimEvent.Type.DUCKLING_LOST:
			Audio.play_sfx(&"peep", 0.3)
			hud.pop(hud.tr("POP_DUCKLING_LOST"), at, Palette.CORAL, "duckling")
		SimEvent.Type.DUCK_LOAD:
			Audio.play_sfx(&"quack_short", 0.15)
			world.squash_crate(roundi(event.value))
		SimEvent.Type.HOIST:
			Audio.play_sfx(&"creak_a", 0.12)
			Audio.play_sfx(&"thunk", 0.1)
			world.squash_crate(roundi(event.value))


## What the crates do on their own. Returns false for any other event.
func _special_crate(event: SimEvent, at: Vector2) -> bool:
	match event.type:
		SimEvent.Type.CRATE_HOP:
			Audio.play_sfx(&"bleat", 0.12)
			world.squash_crate(event.who)
			hud.pop(hud.tr("POP_HOP"), at, Palette.ACCENT, "hop")
		SimEvent.Type.CRATE_BLAST:
			Audio.play_sfx(&"fizz", 0.06)
			Audio.play_sfx(&"whoosh")
			world.add_jolt(0.8)
			world.splash(event.position, 1.5)
			_squash_crew(0.6)
			hud.pop(hud.tr("POP_BLAST"), at, Palette.CORAL)
		SimEvent.Type.CRATE_COLD:
			Audio.play_sfx(&"deny")
			world.squash_crate(event.who)
			hud.pop(hud.tr("POP_COLD"), at, Palette.WATER)
		SimEvent.Type.CRATE_CALM:
			Audio.play_sfx(&"relief", 0.05)
			hud.pop(hud.tr("POP_CALM"), at, Palette.positive())
		SimEvent.Type.CRATE_GASP:
			Audio.play_sfx(&"deny")
			world.squash_crate(event.who)
			hud.pop(hud.tr("POP_GASP"), at, Palette.WATER)
		SimEvent.Type.CRATE_SOGGY:
			Audio.play_sfx(&"splash_small", 0.1)
			world.squash_crate(event.who)
			hud.pop(hud.tr("POP_SOGGY"), at, Palette.CORAL)
		SimEvent.Type.CRATE_FLAP:
			Audio.play_sfx(&"whoosh", 0.2)
			world.squash_crate(event.who)
			hud.pop(hud.tr("POP_FLAP"), at, Palette.ACCENT, "flap")
		SimEvent.Type.PARROT:
			var call: int = clampi(roundi(event.value), 0, CallDefs.count() - 1)
			Audio.play_sfx(CallDefs.WHISTLES[call], 0.25)
			world.squash_crate(event.who)
			var text: String = hud.tr("POP_PARROT").format(
				{"call": hud.tr(CallDefs.name_key(call))}
			)
			hud.pop(text, at, Palette.ACCENT, "parrot")
		_:
			return false
	return true


## Buckets, ducks that take over and ducks that see through fog.
func _helpers(event: SimEvent) -> void:
	match event.type:
		SimEvent.Type.BAIL:
			if event.value < 0.0:
				Audio.play_sfx(&"clack", 0.2)
			else:
				Audio.play_sfx(&"scoop", 0.15)
				world.bucket(event.who)
		SimEvent.Type.QUACK:
			if calls != null:
				calls.show_duck(event.who, roundi(event.value))
		SimEvent.Type.WISP:
			if event.who >= 0:
				Audio.play_sfx(&"wisp")
		SimEvent.Type.RELIEF:
			Audio.play_sfx(&"relief" if event.value > 0.5 else &"quack")


## A duck got it wrong. Only now and then worth a text, the face says the rest.
func _slip(event: SimEvent) -> void:
	var slip: int = clampi(roundi(event.value), 0, SLIP_KEYS.size() - 1)
	world.blunder(event.who, slip)
	Audio.play_sfx(&"quack_sleepy" if slip == RowBot.Slip.MISSED else &"quack_short", 0.12)
	if slip > 0 and _is_worth_saying("slip"):
		var at: Vector2 = world.project(event.position) + Vector2(120.0, 0.0)
		hud.pop(hud.tr(SLIP_KEYS[slip]), at, Color("fff1d0"), "slip")


## What to call after a crate that leaves. Several at once are counted: nobody reads four lines.
func _farewell(snapshot: LegSnapshot, id: int) -> String:
	var now: int = Time.get_ticks_msec()
	_gone = _gone + 1 if now - _gone_at < PopBoard.LIFE_MSEC else 1
	_gone_at = now
	if _gone > 1:
		return hud.tr("POP_OVERBOARD_MANY").format({"count": _gone})
	return _crate_text(snapshot, id, next_key(OVERBOARD_KEYS))


## The next of a set of words for the same thing.
func next_key(keys: Array[String]) -> String:
	var turn: int = _turns.get(keys[0], -1) + 1
	_turns[keys[0]] = turn
	return keys[turn % keys.size()]


func _bump(event: SimEvent) -> void:
	_near.bumped()
	var power: float = clampf(event.value / 4.0, 0.15, 1.0)
	Audio.play_sfx(&"thunk_big" if event.value > 2.4 else &"thunk", 0.15)
	world.wobble_crew(power * 0.8)
	if event.value > 1.2:
		_squash_crew(power * 0.5)
		Audio.play_sfx(&"boing_low" if event.value > 2.4 else &"boing", 0.12)
	world.add_jolt(power)
	world.chips(event.position, power)
	world.splash(event.position, power * 0.9)
	Audio.play_sfx(&"splash_small", 0.2)
	if event.value > 2.4:
		for model: CharacterModel in world.everyone():
			model.toss(0.25 + 0.5 * power)
		# One word for a knock: a stroke that went wrong because of it says nothing.
		var word: String = hud.tr(next_key(OUCH_KEYS))
		hud.pop(word, world.project(event.position), Palette.CORAL, "slip")


func _crew(event: SimEvent, at: Vector2, snapshot: LegSnapshot) -> void:
	match event.type:
		SimEvent.Type.SPLASH:
			Audio.play_sfx(&"splash_big", 0.1)
			Audio.play_sfx(&"glug", 0.15)
			world.splash(event.position, 1.3)
			world.wobble_crew(0.35)
			hud.pop(_blame(hud.tr(next_key(SPLASH_KEYS)), event.who), at, Palette.WATER)
		SimEvent.Type.CLIMB:
			Audio.play_sfx(&"place", 0.1)
			world.squash_player(event.who)
		SimEvent.Type.PULL:
			Audio.play_sfx(&"grab", 0.1)
			world.squash_player(event.who)
			hud.pop(_blame(hud.tr("POP_HEAVE"), roundi(event.value)), at, Palette.positive())
		SimEvent.Type.BONK:
			Audio.play_sfx(&"thunk", 0.1)
			Audio.play_sfx(&"boing", 0.2)
			world.add_jolt(0.5)
			hud.pop(_blame(hud.tr("POP_BONK"), event.who), at, Palette.CORAL)
		SimEvent.Type.RESCUE:
			Audio.play_sfx(&"quack")
			hud.pop(hud.tr("POP_RESCUE"), at, Palette.ACCENT)
		SimEvent.Type.GRAB:
			Audio.play_sfx(&"grab", 0.1)
			world.squash_player(event.who)
		SimEvent.Type.PLACE:
			Audio.play_sfx(&"place", 0.1)
			world.squash_player(event.who)
		SimEvent.Type.SIT, SimEvent.Type.STAND:
			Audio.play_sfx(&"creak_a", 0.1)
			world.squash_player(event.who)
		SimEvent.Type.CAST_OFF:
			Audio.play_sfx(&"sync")
			hud.pop(hud.tr("POP_CAST_OFF"), at, Palette.ACCENT)
			if not leg_key.is_empty():
				hud.announce_leg(leg_key)
		SimEvent.Type.FINISH:
			# The panel opens a moment later and plays the fanfare or the sting.
			arrived = true
			world.cheer(2.5)
			Audio.play_sfx(&"hooray")
			var high: Vector2 = world.project(snapshot.boat_position, 4.6)
			hud.pop(hud.tr("POP_ARRIVED"), high, Palette.ACCENT, "arrived")
		SimEvent.Type.SUNK:
			# Sunk or too late: the boat goes down before the end panel opens.
			arrived = true
			if snapshot.outcome != LegResult.Outcome.LATE:
				Audio.play_sfx(&"glug")
				Audio.play_sfx(&"splash_big", 0.1)
				var low: Vector2 = world.project(snapshot.boat_position, 3.6)
				hud.pop(hud.tr("POP_SUNK"), low, Palette.WATER, "arrived")
		SimEvent.Type.HONK:
			Audio.play_sfx(&"honk" if event.value > 0.5 else &"shout", 0.05)
			hud.pop(hud.tr("POP_HONK" if event.value > 0.5 else "POP_HEY"), at, Palette.ACCENT)
		SimEvent.Type.DENY:
			if event.who == my_slot:
				Audio.play_sfx(&"deny")


## True once after the leg ended on screen.
func take_arrival() -> bool:
	var was: bool = arrived
	arrived = false
	return was


## In a crew a mishap names the player: "Anna: TOO FAST!". The own one says YOU.
func _blame(text: String, slot: int) -> String:
	if names.size() < 2 or slot < 0 or slot >= names.size():
		return text
	var who: String = hud.tr("TAG_YOU") if slot == my_slot else names[slot].left(CrewTags.LONGEST)
	return hud.tr("POP_WHO").format({"name": who, "what": text})


## The player at an oar, -1 for a duck.
static func _rower(snapshot: LegSnapshot, seat: int) -> int:
	if seat < 0 or seat >= snapshot.oar_owner.size():
		return -1
	return snapshot.oar_owner[seat]


func _crate_text(snapshot: LegSnapshot, id: int, key: String) -> String:
	var label: String = ""
	if id >= 0 and id < snapshot.crate_type.size():
		label = hud.tr(CrateDefs.label_key(snapshot.crate_type[id]))
	return hud.tr(key).format({"crate": label})
