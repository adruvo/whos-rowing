class_name OpenNews
extends RefCounted
## The open river in words (docs/open-river.md): how far the crew is, what the last stretch brought,
## and how it ended. Reads the "open" part of a VoyageState.


## The run of a state, empty on every other voyage.
static func run(state: Dictionary) -> Dictionary:
	return VoyageState.dictionary(state, "open")


static func is_open(state: Dictionary) -> bool:
	return not run(state).is_empty()


## "The open river, stretch 7".
static func title(state: Dictionary) -> String:
	return _say("OPEN_TITLE", {"number": MixCode.number(VoyageState.number(state, "stage"))})


static func buoys(state: Dictionary) -> String:
	return _say("OPEN_BUOYS", {"count": VoyageState.number(run(state), "buoys")})


## After a stretch: lost, or what it brought.
static func after(state: Dictionary) -> String:
	var now: Dictionary = run(state)
	var left: int = VoyageState.number(now, "buoys")
	if VoyageState.flag(now, "is_lost"):
		var why: String = lost(state)
		return "%s %s" % [why, _say("OPEN_LOST", {"count": left})]
	var prize: int = VoyageState.number(now, "prize")
	if prize == MixCode.Prize.NONE:
		return ""
	var kit: String = VoyageState.text(now, "kit")
	var step: int = VoyageState.number(VoyageState.dictionary(state, "upgrades"), kit)
	return _say("OPEN_PRIZE", {"what": WayBoard.prize_text(prize, kit, step)})


## Why the last stretch did not count.
static func lost(state: Dictionary) -> String:
	var result: LegResult = LegResult.from_dict(VoyageState.dictionary(state, "result"))
	if not result.is_success():
		return SeasonNews.short(result)
	var big: int = StageDefs.big_kind(VoyageState.number(state, "stage"), 0)
	return TranslationServer.translate("END_BIG_LOST_" + TroubleDefs.IDS[big].to_upper())


## The headline and the line under it at the very end.
static func ended(state: Dictionary, best: int) -> PackedStringArray:
	var far: int = VoyageState.number(run(state), "behind")
	var key: String = "OPEN_ENDED_BEST" if far > 0 and far >= best else "OPEN_ENDED"
	return PackedStringArray(
		[_say("OPEN_END_TITLE", {"count": far}), _say(key, {"count": far, "best": best})]
	)


static func _say(key: String, values: Dictionary) -> String:
	return TranslationServer.translate(key).format(values)
