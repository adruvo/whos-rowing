class_name PrankFeedback
extends RefCounted
## What is heard, seen and read when somebody lays hands on a friend (Pranks). Part of
## GameFeedback. Every machine shows the same: the props in the boat (PrankShow), the word and the
## photograph on the screen (PrankPoster), the voices of both.

const KEYS: Dictionary[int, String] = {
	Pranks.Trick.HAT: "POP_PRANK_HAT",
	Pranks.Trick.HAT_BACK: "POP_PRANK_BACK",
	Pranks.Trick.HEAD: "POP_PRANK_HEAD",
	Pranks.Trick.TOSS: "POP_PRANK_TOSS",
	Pranks.Trick.EAR: "POP_PRANK_EAR",
}
## Pictures that are shown at once. The other moments wait for the court.
const SHOWN: Array[Incident.Kind] = [
	Incident.Kind.HAT, Incident.Kind.HEAD, Incident.Kind.EAR, Incident.Kind.TOSS
]

var show: PrankShow = PrankShow.new()
var poster: PrankPoster = PrankPoster.new()

var _world: WorldView


func _init(world: WorldView, hud: Hud) -> void:
	_world = world
	world.boat_root.add_child(show)
	hud.add_child(poster)


## Returns false for any other event.
func handle(event: SimEvent) -> bool:
	if event.type != SimEvent.Type.PRANK:
		return false
	var trick: Pranks.Trick = Pranks.trick_of(event.value)
	var by: int = Pranks.author_of(event.value)
	var people: Array[CharacterModel] = _world.everyone()
	if maxi(event.who, by) >= people.size() or event.who < 0 or not KEYS.has(trick):
		return true
	var victim: CharacterModel = people[event.who]
	var joker: CharacterModel = people[by]
	match trick:
		Pranks.Trick.HAT, Pranks.Trick.HAT_BACK:
			Audio.play_sfx(&"whoosh", 0.12)
			var hat: String = _world.rack.hat_of(event.who if trick == Pranks.Trick.HAT else by)
			if not hat.is_empty():
				show.fly_hat(hat, victim, joker)
			joker.cheer(1.5)
			victim.blunder(FaceModel.Mood.OOPS, 2.0)
			victim.glare(joker.crown(), 2.4)
		Pranks.Trick.HEAD:
			Audio.play_sfx(&"thunk_big", 0.1)
			Audio.play_sfx(&"boing", 0.15)
			show.daze(victim)
			victim.squash(1.3)
			victim.wobble(1.0)
			victim.flail(1.3)
			joker.cheer(1.5)
		Pranks.Trick.TOSS:
			Audio.play_sfx(&"whoosh", 0.12)
			Audio.play_sfx(&"boing_low", 0.1)
			joker.squash(-0.8)
			joker.cheer(1.2)
			victim.toss(1.7)
		Pranks.Trick.EAR:
			Audio.play_sfx(&"airhorn", 0.03)
			show.blow(joker, victim)
			victim.toss(1.1)
			victim.flail(1.2)
			victim.blunder(FaceModel.Mood.PANIC, 1.6)
			joker.cheer(0.4)
	Audio.play_pitched(&"yelp", PrankSynth.voice_of(event.who))
	Audio.play_pitched(&"giggle", PrankSynth.voice_of(by))
	var side: float = 1.0 if show.to_local(victim.global_position).x > 0.0 else -1.0
	var color: Color = CharacterModel.shirt_of(event.who)
	poster.shout(poster.tr(KEYS[trick]), _world.crew_on_screen(), side, color)
	return true


## The photograph of a prank is ready: the crew sees at once what it could not see from behind.
func develop(incident: Incident, picture: Texture2D, names: PackedStringArray) -> void:
	if not SHOWN.has(incident.kind) or incident.by == Incident.NOBODY:
		return
	Audio.play_sfx(&"shutter")
	var by: String = _name(names, incident.by)
	poster.hang(picture, incident.by, by, incident.who, _name(names, incident.who))


func _name(names: PackedStringArray, slot: int) -> String:
	var known: String = names[slot] if slot < names.size() else ""
	return poster.tr("LOBBY_ROWER" if known.is_empty() else known).left(CrewTags.LONGEST)
