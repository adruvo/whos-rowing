extends RefCounted
## A guest that plays with both hands (tools/netplay.gd): it makes a leg out of what came over the
## network, as a guest does who takes the helm (LegResume), and lets a bot look at that. It knows
## nothing that a player at this machine could not see.

const Walk: GDScript = preload("res://tools/playtest_base.gd")


## A bot that says when it would row and leaves that to the walk, which knows the line is slow.
class Hands:
	extends AutoPilot

	var wants_to_row: bool = false

	func _row(_leg: LegSim, _me: CrewMember) -> void:
		wants_to_row = true


## How long the answer to a press takes at 120 ms there and back again, with room (ticks).
const ANSWER: int = 26

## The bot would row now: the walk does that.
var rows: bool = false
var _pilot: Hands
var _rest: int = 0
var _voyage: VoyageSim
var _key: String = ""
var _aboard: int = 0
var _told: int = 0


func step(state: Dictionary, slot: int, snapshot: LegSnapshot) -> PlayerInput:
	var key: String = VoyageState.leg_key(state)
	if key != _key:
		_key = key
		var before: Hands = _pilot
		_pilot = Hands.new(slot, 7 + slot, 0.1)
		if before != null:
			_pilot.input.copy_from(before.input)
		var saved: Dictionary = VoyageState.dictionary(state, "save").duplicate(true)
		var crew: int = VoyageState.number(state, "players")
		_voyage = VoyageSim.handed_over(saved, crew, 0, true, snapshot)
	if _voyage != null and _voyage.leg != null:
		# A resumed leg is new and its hands are empty. This one is used again and again.
		for member: CrewMember in _voyage.leg.crew.members:
			member.held = -1
	if _voyage == null or _voyage.leg == null or not LegResume.apply(_voyage.leg, snapshot):
		return _pilot.input
	# Who takes the helm begins again at the oar. A player who stays knows what is in the hands.
	for member: CrewMember in _voyage.leg.crew.members:
		if member.slot < snapshot.player_job.size():
			member.job = snapshot.player_job[member.slot]
	_tell(slot, snapshot)
	_pilot.wants_to_row = false
	rows = false
	if _rest > 0:
		# Until the answer is here nobody knows whether the press sat down or stood up.
		_rest -= 1
		_pilot.input.move = Vector2.ZERO
		return _pilot.input
	var pressed: int = _pilot.input.interact + _pilot.input.grab
	var made: PlayerInput = _pilot.step(_voyage.leg)
	if made.interact + made.grab != pressed:
		_rest = ANSWER
	rows = _pilot.wants_to_row
	return made


## Where the crates went: one line of the first guest for every one that is gone.
func _tell(slot: int, snapshot: LegSnapshot) -> void:
	var aboard: int = 0
	for zone: int in snapshot.crate_zone:
		aboard += 1 if zone in [CrateState.Zone.DECK, CrateState.Zone.HELD] else 0
	var is_news: bool = aboard != _aboard or snapshot.tick / 600 != _told
	_told = snapshot.tick / 600
	if is_news and slot == 1 and snapshot.phase == LegSim.Phase.RIVER:
		print(
			(
				"NET guest: %d crates at %.0f m, roll %.2f, hull %.0f, crew does %s at %s, jobs %s"
				% [
					aboard,
					snapshot.boat_position.y,
					snapshot.roll,
					snapshot.hull,
					Array(snapshot.player_state),
					snapshot.player_position,
					Array(snapshot.player_job)
				]
			)
		)
	_aboard = aboard


## The captain points last. After enough stretches (--most) the last boat goes down.
func point_as_host(walk: Walk, game: Game, leg_index: int) -> void:
	var at: VoyageSim.Phase = VoyageSim.Phase.CROSSROADS
	await walk._until(func() -> bool: return game.voyage.phase == at, 60.0)
	await walk._wait(1.0)
	await walk._shot("leg%d_crossroads" % (leg_index + 1))
	game.command_contract(OpenWater.OFFER + "0")
	print("NET host: the slip of %s says" % OpenNews.title(game.state))
	print("NET host: %s" % game.voyage.last_result.to_dict())
	print(
		(
			"NET host: stretch %d, the crew points %s"
			% [game.voyage.open.number, game.voyage.crossroads.points]
		)
	)
	await walk._until(func() -> bool: return game.voyage.phase == VoyageSim.Phase.LEG, 60.0)
	print(
		(
			"NET host: goes on way %d with %d lifebuoys"
			% [game.voyage.open.way, game.voyage.open.buoys]
		)
	)
	var most: String = DevTools.argument(OS.get_cmdline_user_args(), "--most")
	if not most.is_empty() and leg_index + 1 >= most.to_int():
		# Everybody has to be on the new stretch before it ends.
		await walk._wait(3.0)
		game.voyage.open.buoys = 1
		game.voyage.leg.outcome = LegResult.Outcome.SUNK
		game.voyage.leg.phase = LegSim.Phase.DONE
