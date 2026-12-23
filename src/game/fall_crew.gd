class_name FallCrew
extends RefCounted
## What the crew does at a waterfall, beat by beat (FallShow): one looks over the shoulder, then
## everybody, they turn back and hold their breath, let go of the oars on the way down, come up
## dripping and find out that they are alive.

## How long the first look back takes, and the one of all the others (s).
const FIRST_LOOK: float = 1.3
const ALL_LOOK: float = 0.95


static func play(beat: FallShow.Beat, crew: Array[CharacterModel], lip: Vector3) -> void:
	if crew.is_empty():
		return
	match beat:
		FallShow.Beat.NOTICE:
			var first: CharacterModel = first_to_see(crew)
			first.gaze(lip, FIRST_LOOK)
			first.squash(-0.25)
		FallShow.Beat.ALL_SEE:
			for model: CharacterModel in crew:
				model.gaze(lip, ALL_LOOK)
				model.squash(-0.35)
		FallShow.Beat.PLUNGE:
			for model: CharacterModel in crew:
				model.squash(-0.5)
		FallShow.Beat.POOL:
			for model: CharacterModel in crew:
				model.soak()
				model.squash(0.9)
				model.wobble(0.7)
		FallShow.Beat.ALIVE:
			for model: CharacterModel in crew:
				model.cheer(1.9)


## A duck sees it first when there is one: people never listen.
static func first_to_see(crew: Array[CharacterModel]) -> CharacterModel:
	for model: CharacterModel in crew:
		if model.is_duck:
			return model
	return crew[crew.size() - 1]


## The face of the crew in this part of the scene. usual: what it would show otherwise.
static func mood(show: FallShow, usual: FaceModel.Mood) -> FaceModel.Mood:
	match show.now:
		FallShow.Beat.ALL_SEE:
			return FaceModel.Mood.OOPS if show.age < ALL_LOOK else FaceModel.Mood.HOLD
		FallShow.Beat.EDGE:
			return FaceModel.Mood.HOLD
		FallShow.Beat.PLUNGE:
			return FaceModel.Mood.PANIC
		FallShow.Beat.POOL:
			return FaceModel.Mood.DIZZY if show.age > 0.25 else FaceModel.Mood.HOLD
	return usual
