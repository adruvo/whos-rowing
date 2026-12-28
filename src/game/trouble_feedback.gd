class_name TroubleFeedback
extends RefCounted
## What the crew makes of the trouble on the river: words, faces and bruises. The troublemakers
## have voices of their own (TroubleActor). Part of GameFeedback.

## Beats with a word, as the end of the key POP_TROUBLE_<ID>_<BEAT>.
const WORDS: Dictionary[int, String] = {
	Trouble.Beat.HURT: "HURT",
	Trouble.Beat.SLIP: "SLIP",
	Trouble.Beat.BEATEN: "BEATEN",
	Trouble.Beat.PLEASED: "PLEASED",
	Trouble.Beat.WON: "WON",
}

## Whoever gets these wrong is not hurt, only looked at.
const ONLY_WRONG: PackedByteArray = [
	TroubleDefs.Kind.TROLL,
	TroubleDefs.Kind.NET,
	TroubleDefs.Kind.CUSTOMS,
	TroubleDefs.Kind.CATFISH,
]

## Everybody has to do something else at once when these make their move, so it is shouted.
const ON_THE_MOVE: PackedByteArray = [TroubleDefs.Kind.CUSTOMS, TroubleDefs.Kind.CATFISH]


## The key of the word for an event, "" for none.
static func word_of(kind: int, beat: Trouble.Beat) -> String:
	if not WORDS.has(beat) or kind == TroubleDefs.Kind.NONE:
		return ""
	return "POP_%s_%s" % [TroubleDefs.name_key(kind), WORDS[beat]]


## blame puts the name of a player in front of a word (GameFeedback). False for other events.
static func handle(event: SimEvent, world: WorldView, hud: Hud, blame: Callable) -> bool:
	if event.type != SimEvent.Type.TROUBLE:
		return false
	world.guests.troubles.hear(event)
	var kind: int = Trouble.kind_of(event.value)
	var beat: Trouble.Beat = Trouble.beat_of(event.value)
	var who: int = Trouble.who_of(event.who)
	var by: int = Trouble.by_of(event.who)
	if kind == TroubleDefs.Kind.VISITOR:
		_visit(world, hud, event, blame)
		return true
	# Over the heads of the crew and the keys above them (TroubleCue).
	var at: Vector2 = world.project(event.position, 4.8)
	match beat:
		Trouble.Beat.HERE:
			hud.pop(hud.tr(TroubleDefs.name_key(kind)), at, Color("fff1d0"), "trouble")
			_everybody_looks(world, event.position)
		Trouble.Beat.HURT:
			_hurt(world, kind, who)
			_say(hud, word_of(kind, beat), at, Palette.CORAL, blame, who)
		Trouble.Beat.SLIP:
			Audio.play_sfx(&"slap" if kind == TroubleDefs.Kind.BEAVERS else &"deny", 0.1)
			_hurt(world, kind, who)
			_say(hud, word_of(kind, beat), at, Palette.CORAL, blame, who)
		Trouble.Beat.MOVES:
			if kind in ON_THE_MOVE:
				var key: String = "POP_%s_MOVES" % TroubleDefs.name_key(kind)
				_say(hud, key, at, Palette.ACCENT, blame, -1)
		Trouble.Beat.HIT, Trouble.Beat.HELP:
			if by >= 0 and by < world.guests.troubles.stage.players.size():
				world.guests.troubles.stage.players[by].squash(-0.2)
		Trouble.Beat.BEATEN:
			Audio.play_sfx(&"hooray", 0.05)
			world.cheer(1.6)
			_say(hud, word_of(kind, beat), at, Palette.positive(), blame, by)
		Trouble.Beat.PLEASED:
			Audio.play_sfx(&"relief", 0.05)
			world.cheer(0.9)
			_say(hud, word_of(kind, beat), at, Palette.ACCENT, blame, by)
			_price(world, hud, kind, event.position)
		Trouble.Beat.WON:
			for model: CharacterModel in world.everyone():
				model.blunder(FaceModel.Mood.OOPS, 1.1)
				model.gaze(world.sim_to_world(event.position, 1.0), 2.4)
			_say(hud, word_of(kind, beat), at, Palette.CORAL, blame, -1)
			_price(world, hud, kind, event.position)
	return true


## A visitor of the open river has words of its own for everything (VisitorDefs.key).
static func _visit(world: WorldView, hud: Hud, event: SimEvent, blame: Callable) -> void:
	var actor: TroubleActor = world.guests.troubles.find(TroubleDefs.Kind.VISITOR)
	var visitor: int = actor.now.count if actor != null else 0
	var at: Vector2 = world.project(event.position, 4.8)
	match Trouble.beat_of(event.value):
		Trouble.Beat.HERE:
			hud.pop(hud.tr(VisitorDefs.key(visitor)), at, Color("fff1d0"), "trouble")
			_everybody_looks(world, event.position)
		Trouble.Beat.HIT:
			Audio.play_sfx(&"pickup", 0.1)
		Trouble.Beat.PLEASED:
			Audio.play_sfx(&"hooray", 0.05)
			world.cheer(1.6)
			hud.pop(hud.tr(VisitorDefs.key(visitor, "GIFT")), at, Palette.positive(), "trouble")
			var tip: int = TroubleVisitor.tip_of(visitor)
			if tip > 0:
				hud.pop("+%d" % tip, world.project(event.position, 3.4), Palette.ACCENT, "price")
		Trouble.Beat.WON:
			var who: int = Trouble.who_of(event.who)
			_say(hud, VisitorDefs.key(visitor, "MISSED"), at, Palette.CORAL, blame, who)


## What the crate that is gone would have paid at the yard: an answer may be dear, but not secretly.
static func _price(world: WorldView, hud: Hud, kind: int, at: Vector2) -> void:
	var stage: TroubleStage = world.guests.troubles.stage
	for record: TroubleRecord in stage.picture.troubles:
		if record.kind == kind and record.goods >= 0 and record.goods < stage.types.size():
			var type: int = stage.types[record.goods]
			var coins: int = CrateDefs.payout(type, stage.picture.crate_condition[record.goods])
			var text: String = hud.tr("POP_PRICE").format({"coins": coins})
			hud.pop(text, world.project(at, 3.4), Palette.CORAL, "price")
			return


static func _say(
	hud: Hud, key: String, at: Vector2, color: Color, blame: Callable, who: int
) -> void:
	var text: String = blame.call(hud.tr(key), who)
	hud.pop(text, at, color, "trouble")


## A slap, a bite or a wrong note: whoever it was shows it, the others have an opinion.
static func _hurt(world: WorldView, kind: int, who: int) -> void:
	var model: CharacterModel = world.guests.troubles.stage.player(who)
	if model == null:
		return
	if kind in ONLY_WRONG:
		model.blunder(FaceModel.Mood.OOPS)
		for other: CharacterModel in world.everyone():
			if other != model:
				other.glare(model.crown())
		return
	Audio.play_sfx(&"scream", 0.2)
	model.blunder(FaceModel.Mood.PANIC, 0.9)
	model.toss(0.5)
	model.wobble(0.8)


static func _everybody_looks(world: WorldView, at: Vector2) -> void:
	for model: CharacterModel in world.everyone():
		model.gaze(world.sim_to_world(at, 1.0), 1.6)
