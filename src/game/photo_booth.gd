class_name PhotoBooth
extends Node
## Takes the pictures for the river court (docs/whose-fault.md): real renders of the leg from a
## second camera, in front of the face it is about, each drawn once at the moment itself. Every
## machine takes its own from the events it hears, so nothing of them goes over the network: the
## captain only says which moments the court has chosen.

## A picture is on its paper, or could not be taken.
signal developed(incident: Incident, picture: Texture2D)
signal spoiled(incident: Incident)

const SIZE: Vector2i = Vector2i(512, 384)
## Pictures kept. When all are full the one that is worth least makes room.
const FRAMES: int = 6
## Never two pictures closer together than this (s): each costs one more look at the river.
const REST: float = 0.15
## How long after the event the picture is best (s), per Incident.Kind.
const DELAYS: PackedFloat32Array = [
	0.12,
	0.1,
	0.22,
	0.12,
	0.35,
	0.15,
	0.25,
	0.2,
	0.2,
	0.12,
	0.25,
	0.3,
	0.9,
	0.2,
	0.15,
	0.3,
	0.3,
	0.35,
	0.6,
	0.05,
	0.12,
	0.7,
]
## How long after that a moment can still be shown (s). A picture without the faces or without the
## thing itself is not taken (PhotoEye): the next good look within this time is, or none.
const PATIENCE: PackedFloat32Array = [
	1.2,
	0.7,
	0.8,
	0.6,
	0.5,
	0.6,
	0.8,
	2.5,
	1.6,
	0.6,
	0.35,
	0.9,
	0.5,
	1.2,
	1.0,
	1.0,
	1.6,
	1.5,
	2.5,
	0.9,
	1.4,
	0.9
]
## So long until the next try (s): looking for a place is work.
const TRY_AGAIN: float = 0.07


## A picture that was taken, or is about to be.
class Photo:
	extends RefCounted

	var incident: Incident
	var view: SubViewport
	var camera: Camera3D
	var wait: float = 0.0
	var patience: float = 0.0
	var is_taken: bool = false


## How many pictures this booth has taken, for the tools.
var taken: int = 0

var _world: WorldView
var _eye: PhotoEye = PhotoEye.new()
var _photos: Array[Photo] = []
var _rest: float = 0.0
var _people: int = 0
var _warm: int = 0


func _init(world: WorldView) -> void:
	_world = world
	name = "PhotoBooth"


func _ready() -> void:
	for index: int in FRAMES:
		var photo: Photo = Photo.new()
		photo.view = SubViewport.new()
		photo.view.size = SIZE
		photo.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		photo.view.positional_shadow_atlas_size = 0
		photo.view.handle_input_locally = false
		photo.camera = Camera3D.new()
		photo.camera.fov = PhotoEye.FOV
		photo.camera.far = 220.0
		photo.view.add_child(photo.camera)
		add_child(photo.view)
		_photos.append(photo)


## A new leg: the old pictures are history.
func clear(river: River = null) -> void:
	_eye.begin(river)
	_warm = 0
	for photo: Photo in _photos:
		photo.incident = null
		photo.is_taken = false
	_rest = 0.0


## Draws every frame once behind the curtain, one per call, so that the first real picture does not
## have to set up anything. True when there is nothing left to warm up.
func warm_up() -> bool:
	if _warm >= _photos.size():
		return true
	if _world.is_loading() or _world.everyone().is_empty():
		return false
	var face: Vector3 = _world.everyone()[0].crown()
	var from: Vector3 = face + Vector3(0.0, 1.0, 2.5 + float(_warm))
	_photos[_warm].camera.look_at_from_position(from, face)
	_shoot(_photos[_warm])
	_warm += 1
	return false


## Something happened on the screen.
func see(event: SimEvent, snapshot: LegSnapshot) -> void:
	_people = snapshot.player_state.size()
	var incident: Incident = Incident.of(event, _faces(snapshot), snapshot.tick)
	if incident == null or _person(incident.who) == null:
		return
	var photo: Photo = null
	for old: Photo in _photos:
		if old.incident == null or snapshot.tick - old.incident.tick > IncidentLog.ONE_MOMENT:
			continue
		if old.incident.who == incident.who:
			# One moment has one picture: the better half of it.
			if old.incident.weight() >= incident.weight():
				return
			photo = old
	if photo == null:
		photo = _frame_for(incident)
	if photo == null:
		return
	photo.incident = incident
	photo.is_taken = false
	photo.wait = DELAYS[incident.kind]
	photo.patience = PATIENCE[incident.kind]


## An empty frame, else the one of least worth, null when this is worth no more than that.
func _frame_for(incident: Incident) -> Photo:
	var least: Photo = null
	for photo: Photo in _photos:
		if photo.incident == null:
			return photo
		if least == null or photo.incident.weight() < least.incident.weight():
			least = photo
	return least if least.incident.weight() < incident.weight() else null


func _process(delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	for photo: Photo in _photos:
		if photo.incident == null or photo.is_taken:
			continue
		photo.wait -= delta
		if photo.wait > 0.0 or _rest > 0.0:
			continue
		if _aim(photo):
			_shoot(photo)
			_rest = REST
			photo.is_taken = true
			taken += 1
			developed.emit(photo.incident, photo.view.get_texture())
		else:
			photo.patience -= TRY_AGAIN
			photo.wait = TRY_AGAIN
			if photo.patience < 0.0:
				spoiled.emit(photo.incident)
				photo.incident = null
		return


func _shoot(photo: Photo) -> void:
	photo.view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Puts the camera where the faces are seen. False while there is no good place.
func _aim(photo: Photo) -> bool:
	var place: PhotoEye.Place = _eye.find(photo.incident, _world, _people)
	if place == null:
		return false
	photo.camera.look_at_from_position(place.from, place.at)
	# Nobody holds a camera straight in a boat.
	photo.camera.rotate_object_local(Vector3.BACK, 0.05 if photo.incident.tick % 2 == 0 else -0.06)
	return true


## The picture of a moment the court talks about, null when this machine has none: it joined late,
## or two things happened at once.
func picture(kind: int, who: int, by: int, tick: int) -> Texture2D:
	var best: Photo = null
	var least: int = IncidentLog.ONE_MOMENT * 2
	for photo: Photo in _photos:
		if photo.incident == null or not photo.is_taken or photo.incident.kind != kind:
			continue
		if Incident.names_someone(photo.incident.kind):
			if photo.incident.who != who or photo.incident.by != by:
				continue
		var apart: int = absi(photo.incident.tick - tick)
		if apart < least:
			least = apart
			best = photo
	return best.view.get_texture() if best != null else null


func has_picture(incident: Incident) -> bool:
	return picture(incident.kind, incident.who, incident.by, incident.tick) != null


## All pictures of this leg by their moment, for the tools that look at them.
func album() -> Dictionary[String, Texture2D]:
	var all: Dictionary[String, Texture2D] = {}
	for photo: Photo in _photos:
		if photo.is_taken:
			var kind: String = Incident.IDS[photo.incident.kind]
			all["%s_%d" % [kind, photo.incident.tick]] = photo.view.get_texture()
	return all


func _person(slot: int) -> CharacterModel:
	var all: Array[CharacterModel] = _world.everyone()
	return all[slot] if slot >= 0 and slot < mini(_people, all.size()) else null


## Where everybody is, as in IncidentLog.faces_of, from what is on the screen.
static func _faces(snapshot: LegSnapshot) -> PackedVector2Array:
	var faces: PackedVector2Array = PackedVector2Array()
	var heading: float = snapshot.boat_heading
	for slot: int in snapshot.player_state.size():
		var at: Vector2 = snapshot.player_position[slot]
		match snapshot.player_state[slot]:
			CrewMember.State.AWAY:
				faces.append(Vector2.INF)
			CrewMember.State.SWIMMING:
				faces.append(snapshot.boat_position + at)
			_:
				var right: Vector2 = Vector2(cos(heading), -sin(heading))
				var ahead: Vector2 = Vector2(sin(heading), cos(heading))
				faces.append(snapshot.boat_position + right * at.x + ahead * at.y)
	return faces
