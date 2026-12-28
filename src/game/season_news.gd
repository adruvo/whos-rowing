class_name SeasonNews
extends RefCounted
## What the season has to say in words (docs/season.md): the line of the big one on the river, and
## after a voyage the goal of tonight and the goal of the season.


## One line for the river, "" for nothing to say: how the big one stands, or that too few crates are
## left to arrive.
static func river_line(picture: LegSnapshot, stage: int, level: int = 0) -> String:
	var asks: bool = StageDefs.has_rule(stage) or DifficultyDefs.is_counted(level)
	if not asks or picture.phase != LegSim.Phase.RIVER:
		return ""
	for record: TroubleRecord in picture.troubles:
		if TroubleDefs.is_big(record.kind) and not record.is_over():
			var text: String = _of_big_one(picture, record)
			if not text.is_empty():
				return text
	if StageDefs.rule(stage) == StageDefs.Rule.LUNCH:
		# What she eats counts as arrived, and she is gone from the picture later.
		return ""
	var aboard: int = picture.aboard_count()
	var all: int = picture.loaded
	for zone: int in picture.crate_zone:
		all += 1 if zone == CrateState.Zone.DOCK else 0
	if StageDefs.rule(stage) == StageDefs.Rule.POST:
		aboard = StageRules.post_count(aboard, picture.served, all)
	var needed: int = StageRules.needed(stage, level, all, _crew(picture))
	if aboard < needed:
		return _say("LINE_TOO_FEW", {"count": aboard, "needed": needed})
	return ""


static func _crew(picture: LegSnapshot) -> int:
	return picture.player_state.size() - picture.player_state.count(CrewMember.State.AWAY)


static func _of_big_one(picture: LegSnapshot, now: TroubleRecord) -> String:
	match now.kind:
		TroubleDefs.Kind.WEDDING:
			if now.phase == TroubleRecord.Phase.BUSY:
				return _say("LINE_CHORDS", {"now": now.count, "total": TroubleWedding.CHORDS})
			return _say("LINE_CAKE", {"part": roundi((1.0 - now.progress) * 100.0)})
		TroubleDefs.Kind.REGATTA:
			var ahead: int = roundi(now.place.y - picture.boat_position.y)
			var key: String = "LINE_BEHIND" if ahead > 0 else "LINE_LEAD"
			return _say(key, {"far": absi(ahead)})
		TroubleDefs.Kind.BELL:
			if now.phase == TroubleRecord.Phase.HERE:
				var left: float = (1.0 - now.progress) / TroubleBell.PUSH
				return _say("LINE_DOOR", {"count": maxi(ceili(left - 0.05), 1)})
		TroubleDefs.Kind.LUNCH:
			if now.goods >= 0 and now.goods < picture.crate_type.size():
				var type: int = picture.crate_type[now.goods]
				var crate: String = TranslationServer.translate(CrateDefs.label_key(type))
				return _say("LINE_LUNCH", {"crate": crate, "now": TroubleLunch.courses(now)})
		TroubleDefs.Kind.CUSTOMS:
			var most: int = TroubleCustoms.marks(_crew(picture))
			var is_up: bool = now.phase == TroubleRecord.Phase.BUSY
			var line: String = "LINE_FREEZE" if is_up else "LINE_CUSTOMS"
			return _say(line, {"now": now.count, "total": most})
		TroubleDefs.Kind.CATFISH:
			if now.phase == TroubleRecord.Phase.HERE:
				var is_left: bool = TroubleCatfish.pull_of(now) < 0
				var part: int = roundi(now.progress * 100.0)
				return _say("LINE_PULL_LEFT" if is_left else "LINE_PULL_RIGHT", {"part": part})
	return ""


## Why a stretch of the open river was lost, in one line.
static func short(result: LegResult) -> String:
	if result.outcome == LegResult.Outcome.DELIVERED:
		return _say("END_FEW_TEXT", {"count": result.delivered, "needed": result.needed})
	return TranslationServer.translate(EndPanel.reason_key(false, false, result))


## The next thing in reach.
static func tonight(saved: Dictionary, full_game: bool) -> String:
	var goal: Vector2i = Season.tonight(saved, full_game)
	var keys: PackedStringArray = [
		"GOAL_ARRIVE", "GOAL_BIG", "GOAL_WISH", "GOAL_FOLLY", "GOAL_DONE"
	]
	var stage: String = TranslationServer.translate(StageDefs.name_key(goal.y))
	var what: String = _say(keys[goal.x], {"stage": stage, "number": goal.y + 1})
	return _say("END_TONIGHT", {"goal": what})


## The big one the season is about now, and all the seals.
static func season(saved: Dictionary, full_game: bool) -> String:
	var big: int = Season.big_ahead(saved)
	var next: int = Season.next(saved, full_game)
	var far: int = big - next if next >= 0 else 0
	var stage: String = TranslationServer.translate(StageDefs.name_key(big))
	var what: String = _say("GOAL_NEAR", {"stage": stage})
	if far > 0:
		what = _say("GOAL_FAR", {"stage": stage, "count": far})
	if Season.has(saved, big, StageDefs.ARRIVED):
		what = TranslationServer.translate("GOAL_DONE")
	return _say("END_SEASON", {"goal": what, "now": Season.total(saved), "total": Season.most()})


## Why a stage was not won, "" when it was. For the end panel.
static func lost(state: Dictionary, result: LegResult) -> String:
	var stage: int = VoyageState.stage(state)
	if not StageDefs.is_stage(stage) or VoyageState.flag(state, "won"):
		return ""
	if result.is_success():
		return TranslationServer.translate(
			"END_BIG_LOST_" + TroubleDefs.IDS[StageDefs.BIG[StageDefs.rule(stage)]].to_upper()
		)
	if result.outcome == LegResult.Outcome.DELIVERED:
		return _say("END_FEW_TEXT", {"count": result.delivered, "needed": result.needed})
	return ""


static func _say(key: String, words: Dictionary) -> String:
	return TranslationServer.translate(key).format(words)
