class_name StationHints
extends RefCounted
## What the hints say about the four places of the boat (docs/stations.md): the key of the place
## somebody stands at, and one line per leg for a place this player has never worked at, at the
## moment the river asks for it. Whoever has done it once does not get the line again.

const KEYS: Dictionary[Station.Job, String] = {
	Station.Job.PUMP: "HINT_PUMP",
	Station.Job.POLE: "HINT_POLE",
	Station.Job.TILLER: "HINT_TILLER",
	Station.Job.CARGO: "HINT_CARGO",
}
const LESSONS: Dictionary[Station.Job, String] = {
	Station.Job.PUMP: "TEACH_PUMP",
	Station.Job.POLE: "TEACH_POLE",
	Station.Job.TILLER: "TEACH_TILLER",
	Station.Job.CARGO: "TEACH_CARGO",
}
## The first stages of the season teach one thing each, and only that one.
const STAGE_LESSONS: Array[Station.Job] = [
	Station.Job.NONE,
	Station.Job.CARGO,
	Station.Job.PUMP,
]
const LESSON_SECONDS: float = 7.0
## A rock or an edge this far ahead (m) is worth getting up for.
const ROCK_AHEAD: float = 18.0
const FALL_AHEAD: float = 34.0
const WET: float = 0.2

## The leg a lesson was given on (river * 100 + leg), and which.
static var _told: int = -1
static var _lesson: Station.Job = Station.Job.NONE


## The place of a standing player, for the key hints. NONE: nothing to do here with the button.
static func place(snapshot: LegSnapshot, slot: int) -> Station.Job:
	if snapshot.player_state[slot] != CrewMember.State.STANDING:
		return Station.Job.NONE
	if snapshot.player_held[slot] >= 0 or snapshot.phase != LegSim.Phase.RIVER:
		return Station.Job.NONE
	var at: Vector2 = snapshot.player_position[slot]
	var found: Station.Job = Station.place_of(at, Station.crates_in(snapshot))
	return Station.Job.NONE if found == Station.Job.BUCKET else found


## The line above everything else, "" for none: a boat that has seconds left to be saved.
static func alarm(hud: Hud, snapshot: LegSnapshot) -> String:
	var seconds: int = KitRules.seconds_left(snapshot.kit_bits)
	if seconds == 0 or snapshot.phase != LegSim.Phase.RIVER:
		return ""
	return hud.tr("KIT_SINKING").format({"seconds": seconds})


## The lesson of this leg for this player, "" for none.
static func lesson(hud: Hud, river: River, snapshot: LegSnapshot, slot: int) -> String:
	# Alone there is nobody to send: the duck steers, and the rest is said by the key hints.
	if river == null or snapshot.player_job.size() < 2 or snapshot.phase != LegSim.Phase.RIVER:
		return ""
	var job: int = snapshot.player_job[slot]
	if LESSONS.has(job) and not SaveProfile.knows(Save.data, job):
		SaveProfile.learn(Save.data, job)
	var leg: int = river.river_index * 100 + river.leg_index
	if _lesson != Station.Job.NONE and (_told != leg or not is_due(_lesson, river, snapshot)):
		# Said once, by the river, and then never again: whoever stays on the oar has chosen to.
		SaveProfile.learn(Save.data, _lesson)
		_lesson = Station.Job.NONE
	if _told != leg:
		var due: Station.Job = due_job(river, snapshot)
		if due == Station.Job.NONE or SaveProfile.knows(Save.data, due):
			return ""
		_told = leg
		_lesson = due
	elif _lesson == Station.Job.NONE or SaveProfile.knows(Save.data, _lesson):
		return ""
	if _lesson == Station.Job.CARGO and StageDefs.rule(river.stage) == StageDefs.Rule.FRAGILE:
		return hud.tr("TEACH_CARGO_SOFT")
	return hud.tr(LESSONS[_lesson]) if LESSONS.has(_lesson) else ""


## What the river asks for right now that nobody was told about yet. The first leg only rows.
static func due_job(river: River, snapshot: LegSnapshot) -> Station.Job:
	if river.river_index + river.leg_index == 0:
		return Station.Job.NONE
	if river.stage >= 0 and river.stage < STAGE_LESSONS.size():
		var only: Station.Job = STAGE_LESSONS[river.stage]
		if only == Station.Job.NONE or SaveProfile.knows(Save.data, only):
			return Station.Job.NONE
		return only if is_due(only, river, snapshot) else Station.Job.NONE
	for job: Station.Job in [
		Station.Job.CARGO, Station.Job.PUMP, Station.Job.POLE, Station.Job.TILLER
	]:
		if is_due(job, river, snapshot) and not SaveProfile.knows(Save.data, job):
			return job
	return Station.Job.NONE


static func is_due(job: Station.Job, river: River, snapshot: LegSnapshot) -> bool:
	var bow: float = snapshot.boat_position.y + BoatSpec.HALF_LENGTH
	match job:
		Station.Job.PUMP:
			return snapshot.water > WET
		Station.Job.CARGO:
			if StageDefs.rule(river.stage) == StageDefs.Rule.FRAGILE:
				return river.current_at(bow + ROCK_AHEAD) > StationSim.WILD
			for edge: float in river.falls:
				if edge > bow and edge - bow < FALL_AHEAD:
					return true
		Station.Job.POLE:
			var next: int = river.first_rock_at(bow)
			return next < river.rocks.size() and river.rocks[next].y - bow < ROCK_AHEAD
		Station.Job.TILLER:
			return river.river_index > 0 and snapshot.wisp_seat < 0
	return false


## A new voyage begins, or a test: the lines may come again.
static func forget() -> void:
	_told = -1
	_lesson = Station.Job.NONE
