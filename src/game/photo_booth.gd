class_name PhotoBooth
extends Node
## Takes the pictures for the river court (docs/whose-fault.md): real renders of the leg from a
## second camera, in front of the face it is about, each drawn once at the moment itself. Every
## machine takes its own from the events it hears, so nothing of them goes over the network: the
## captain only says which moments the court has chosen.

const SIZE: Vector2i = Vector2i(512, 384)
## Pictures kept. When all are full the one that is worth least makes room.
const FRAMES: int = 6
## Never two pictures closer together than this (s): each costs one more look at the river.
const REST: float = 0.15
## How long after the event the picture is best (s), per Incident.Kind.
const DELAYS: PackedFloat32Array = [
	0.12, 0.1, 0.22, 0.12, 0.35, 0.15, 0.25, 0.2, 0.2, 0.12, 0.25, 0.3, 0.9
]
## Moments of the whole boat are taken from further away.
const CLOSE: float = 2.5
const WIDE: float = 5.2


## A picture that was taken, or is about to be.
class Photo:
	extends RefCounted

	var incident: Incident
	var view: SubViewport
	var camera: Camera3D
	var wait: float = 0.0
	var is_taken: bool = false


## How many pictures this booth has taken, for the tools.
var taken: int = 0

var _world: WorldView
var _river: River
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
		photo.camera.fov = 46.0
		photo.camera.far = 220.0
		photo.view.add_child(photo.camera)
		add_child(photo.view)
		_photos.append(photo)


## A new leg: the old pictures are history.
func clear(river: River = null) -> void:
	_river = river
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
	var from: Vector3 = face + Vector3(0.0, 1.0, CLOSE + float(_warm))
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
		if photo.wait <= 0.0 and _rest <= 0.0 and _aim(photo):
			_shoot(photo)
			_rest = REST
			photo.is_taken = true
			taken += 1
			return


func _shoot(photo: Photo) -> void:
	photo.view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Puts the camera in front of the face, a little to the side, so that the one who did it is in the
## picture, too. False while there is nobody to look at.
func _aim(photo: Photo) -> bool:
	var incident: Incident = photo.incident
	var model: CharacterModel = _person(incident.who)
	if model == null or not model.is_inside_tree():
		return false
	var face: Vector3 = model.crown() - Vector3(0.0, 0.35, 0.0)
	var front: Vector3 = -model.global_basis.z
	front.y = 0.0
	front = front.normalized() if front.length() > 0.01 else Vector3.FORWARD
	var side: Vector3 = Vector3.UP.cross(front)
	var away: float = CLOSE if Incident.names_someone(incident.kind) else WIDE
	var at: Vector3 = face
	var other: CharacterModel = _person(incident.by) if incident.by != incident.who else null
	if other != null and other.is_inside_tree():
		var second: Vector3 = other.crown() - Vector3(0.0, 0.35, 0.0)
		var between: Vector3 = second - face
		if between.length() < 6.0:
			at = face.lerp(second, 0.42)
			away = maxf(away, between.length() * 1.15 + 1.5)
			# From the side on which both are seen, not one behind the other.
			side *= signf(side.dot(between)) if absf(side.dot(between)) > 0.1 else 1.0
	var from: Vector3 = at + (front + side * 0.38).normalized() * away
	from.y = at.y + 0.17 * away
	if not Incident.names_someone(incident.kind) or absf(model.global_basis.z.y) > 0.5:
		# The whole boat, or one that stands on its nose.
		from = _where_faces_are(at, front, away)
	if incident.kind == Incident.Kind.OVERBOARD:
		# From the water: the crate that goes, and the face of whoever let it go.
		at = face + front * 0.45 + Vector3.DOWN * 0.25
		from = at + (front * 1.3 + side * 0.9 + Vector3.UP * 0.3).normalized() * away * 1.25
	if Incident.names_someone(incident.kind):
		var shown: Array[CharacterModel] = [model]
		if other != null and other.is_inside_tree():
			shown.append(other)
		from = _clear_place(at, from, shown)
	if _river != null:
		# Never below the water, which is higher on the other side of a fall.
		from.y = maxf(from.y, RiverScenery.surface_height(_river, -from.z) + 0.55)
	photo.camera.look_at_from_position(from, at)
	# Nobody holds a camera straight in a boat.
	photo.camera.rotate_object_local(Vector3.BACK, 0.05 if incident.tick % 2 == 0 else -0.06)
	return true


## The place nearest to the wanted one from which no crate and no third head hides the faces.
func _clear_place(at: Vector3, wanted: Vector3, shown: Array[CharacterModel]) -> Vector3:
	var best: Vector3 = wanted
	var most: float = -INF
	var way: Vector3 = wanted - at
	for turn: int in [0, 1, -1, 2, -2, 3, -3]:
		for step: int in 3:
			var lifted: Vector3 = way.rotated(Vector3.UP, 0.35 * float(turn))
			lifted.y += 0.4 * float(step) * way.length()
			var from: Vector3 = at + lifted.normalized() * way.length()
			var worth: float = -0.1 * absf(float(turn)) - 0.15 * float(step)
			for model: CharacterModel in shown:
				var face: Vector3 = model.crown() - Vector3(0.0, 0.35, 0.0)
				var looks: Vector3 = -model.global_basis.z.normalized()
				worth += 0.5 * maxf(looks.dot((from - face).normalized()), 0.0)
				worth -= _hidden(face, from, shown)
			if worth > most:
				most = worth
				best = from
	return best


## How much is in the way between a face and the camera.
func _hidden(face: Vector3, from: Vector3, shown: Array[CharacterModel]) -> float:
	var hidden: float = 0.0
	for crate: Vector3 in _world.cargo.middles():
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(crate, face, from)
		hidden += 1.0 if near.distance_to(crate) < 0.55 else 0.0
		# Inside of a crate, or as good as.
		hidden += 4.0 if from.distance_to(crate) < 1.0 else 0.0
	for model: CharacterModel in _world.everyone():
		if shown.has(model) or not model.visible:
			continue
		var head: Vector3 = model.crown() - Vector3(0.0, 0.35, 0.0)
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(head, face, from)
		hidden += 0.8 if near.distance_to(head) < 0.5 else 0.0
		hidden += 4.0 if from.distance_to(head) < 0.9 else 0.0
	return hidden


## From where most faces are seen, among a few places around the boat: over the edge of a waterfall
## everybody looks into the sky.
func _where_faces_are(at: Vector3, front: Vector3, away: float) -> Vector3:
	var people: Array[CharacterModel] = _world.everyone()
	var best: Vector3 = at + front * away
	var most: float = -INF
	for turn: int in 9:
		for lift: float in [0.15, 0.45, 0.8]:
			var way: Vector3 = front.rotated(Vector3.UP, 0.5 * float(turn - 4))
			var from: Vector3 = at + (way + Vector3.UP * lift * 1.4).normalized() * away
			var seen: float = -0.12 * absf(float(turn - 4))
			for model: CharacterModel in people:
				var face: Vector3 = model.crown() - model.global_basis.y.normalized() * 0.35
				var looks: Vector3 = -model.global_basis.z.normalized()
				seen += maxf(looks.dot((from - face).normalized()), 0.0)
			if seen > most:
				most = seen
				best = from
	return best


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
