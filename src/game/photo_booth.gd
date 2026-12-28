class_name PhotoBooth
extends Node
## Takes the pictures for the river court (docs/whose-fault.md): real renders of the leg from a
## second camera, in front of the face it is about, each drawn once at the moment itself. Every
## machine takes its own from the events it hears, so nothing of them goes over the network: the
## captain only says which moments the court has chosen. One camera with one big frame takes them
## all; what it saw is put on paper of its own in the frame after, on the graphics card, so nothing
## is ever read back while somebody rows.

## A picture is on its paper, or could not be taken.
signal developed(incident: Incident, picture: Texture2D)
signal spoiled(incident: Incident)

const SIZE: Vector2i = Vector2i(960, 720)
const SMALL: Vector2i = Vector2i(640, 480)
## Air between the camera and the faces: no more haze than this, and never as dark as the night.
const HAZE: float = 0.3
const LEAST_LIGHT: float = 0.55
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
	var paper: SubViewport
	## How much of the height the biggest face fills.
	var face: float = 0.0
	## Nothing is before the face it is about (PhotoEye.is_clean).
	var is_clean: bool = true
	## Somebody's face can be read in it, the one it is about or two of the crew.
	var has_face: bool = true
	## 2 while the camera looks, 1 while the paper dries, 0 when it can be seen.
	var drying: int = 0
	var wait: float = 0.0
	var patience: float = 0.0
	var is_taken: bool = false


## How many pictures this booth has taken, for the tools.
var taken: int = 0
## What is worth keeping of the legs before this one (PhotoAlbum).
var album: PhotoAlbum = PhotoAlbum.new()

var _world: WorldView
var _eye: PhotoEye = PhotoEye.new()
var _photos: Array[Photo] = []
var _view: SubViewport = SubViewport.new()
var _camera: Camera3D = Camera3D.new()
var _rest: float = 0.0
var _people: int = 0
var _warm: int = 0


func _init(world: WorldView) -> void:
	_world = world
	name = "PhotoBooth"


func _ready() -> void:
	var is_low: bool = Look.level == Look.Level.LOW
	_view.size = SMALL if is_low else SIZE
	_view.msaa_3d = Viewport.MSAA_DISABLED if is_low else Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.positional_shadow_atlas_size = 0
	_view.handle_input_locally = false
	_camera.fov = PhotoEye.FOV
	_camera.far = 220.0
	_view.add_child(_camera)
	add_child(_view)
	for index: int in FRAMES:
		_photos.append(_empty_frame())


func _empty_frame() -> Photo:
	var photo: Photo = Photo.new()
	photo.paper = SubViewport.new()
	photo.paper.size = _view.size
	photo.paper.disable_3d = true
	photo.paper.handle_input_locally = false
	photo.paper.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var print_of: TextureRect = TextureRect.new()
	print_of.texture = _view.get_texture()
	print_of.size = _view.size
	photo.paper.add_child(print_of)
	add_child(photo.paper)
	return photo


## A new leg: the best of the old pictures go into the album, the others are history. is_new: the
## first leg of a voyage has an empty album.
func clear(river: River = null, is_new: bool = false) -> void:
	if is_new:
		for page: Photo in album.empty():
			page.paper.queue_free()
	else:
		keep()
	_eye.begin(river)
	_warm = 0
	for photo: Photo in _photos:
		photo.incident = null
		photo.is_taken = false
		photo.drying = 0
	_rest = 0.0


## Puts the pictures of this leg into the album. A frame that stays there is replaced by a new one.
func keep() -> void:
	for index: int in _photos.size():
		var photo: Photo = _photos[index]
		if photo.incident == null or not photo.is_taken or photo.drying > 0:
			continue
		var out: Photo = album.take(photo)
		if out == photo:
			photo.incident = null
			continue
		_photos[index] = _empty_frame() if out == null else out
		_photos[index].incident = null
		_photos[index].is_taken = false


## Draws every frame once behind the curtain, one per call, so that the first real picture does not
## have to set up anything. True when there is nothing left to warm up.
func warm_up() -> bool:
	if _warm >= _photos.size():
		return true
	if _world.is_loading() or _world.everyone().is_empty():
		return false
	var face: Vector3 = _world.everyone()[0].crown()
	var from: Vector3 = face + Vector3(0.0, 1.0, 2.5 + float(_warm))
	_camera.look_at_from_position(from, face)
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


## An empty frame, else the one of least worth, null when this is worth no more than that. Another
## goose is worth less than the first hat: six times the same is no evening.
func _frame_for(incident: Incident) -> Photo:
	for photo: Photo in _photos:
		if photo.incident == null:
			return photo
	var least: Photo = null
	for photo: Photo in _photos:
		if least == null or PhotoAlbum.worth(photo, _photos) < PhotoAlbum.worth(least, _photos):
			least = photo
	var others: Array[Photo] = _photos.duplicate()
	others.erase(least)
	var fresh: Photo = Photo.new()
	fresh.incident = incident
	fresh.face = PhotoAlbum.BIG_FACE
	return least if PhotoAlbum.worth(least, others) < PhotoAlbum.worth(fresh, others) else null


func _process(delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	if _dry():
		return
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
		else:
			photo.patience -= TRY_AGAIN
			photo.wait = TRY_AGAIN
			if photo.patience < 0.0:
				spoiled.emit(photo.incident)
				photo.incident = null
		return


func _shoot(photo: Photo) -> void:
	_camera.environment = _clear_air()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	photo.drying = 2


## What the camera saw goes on its paper. True while that goes on: the camera must not look at
## anything else before.
func _dry() -> bool:
	for photo: Photo in _photos:
		if photo.drying == 0:
			continue
		photo.drying -= 1
		if photo.drying == 1:
			var is_bad: bool = photo.is_taken and photo.incident != null and _is_spoiled(photo)
			if is_bad and photo.patience <= 0.0:
				photo.has_face = false
			elif is_bad:
				# Somebody moved into it: once more, as long as the moment lasts.
				photo.is_taken = false
				photo.wait = TRY_AGAIN
				photo.patience -= TRY_AGAIN
				photo.drying = 0
				return true
			photo.paper.render_target_update_mode = SubViewport.UPDATE_ONCE
		elif photo.is_taken and photo.incident != null:
			developed.emit(photo.incident, photo.paper.get_texture())
		return true
	return false


func _is_spoiled(photo: Photo) -> bool:
	if not photo.is_clean:
		return false
	var model: CharacterModel = _person(photo.incident.who)
	return model != null and not _eye.is_clean(model, _camera.global_position)


## The light of the river as it is now, with less haze before the faces and never pitch dark.
func _clear_air() -> Environment:
	var air: Environment = _world.air.environment.duplicate()
	air.fog_density *= HAZE
	air.fog_sky_affect *= HAZE
	air.ambient_light_energy = maxf(air.ambient_light_energy, LEAST_LIGHT)
	air.ssao_enabled = false
	air.ssr_enabled = false
	return air


## Puts the camera where the faces are seen. False while there is no good place.
func _aim(photo: Photo) -> bool:
	var place: PhotoEye.Place = _eye.find(photo.incident, _world, _people)
	if place == null:
		return false
	_camera.look_at_from_position(place.from, place.at)
	_camera.fov = place.fov
	photo.face = place.face
	photo.is_clean = place.is_clean
	photo.has_face = place.has_face
	# Nobody holds a camera straight in a boat.
	_camera.rotate_object_local(Vector3.BACK, 0.05 if photo.incident.tick % 2 == 0 else -0.06)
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
	return best.paper.get_texture() if best != null else null


func has_picture(incident: Incident) -> bool:
	return picture(incident.kind, incident.who, incident.by, incident.tick) != null


## All pictures of this leg by their moment, for the tools that look at them.
func all_taken() -> Dictionary[String, Texture2D]:
	var all: Dictionary[String, Texture2D] = {}
	for photo: Photo in _photos:
		if photo.is_taken:
			var kind: String = Incident.IDS[photo.incident.kind]
			all["%s_%d" % [kind, photo.incident.tick]] = photo.paper.get_texture()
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
