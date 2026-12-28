class_name PhotoEye
extends RefCounted
## Finds the place for the camera of a photograph (PhotoBooth) and says no to a bad one. A picture
## needs the faces it is about, seen from the front and with nothing before them, the thing it
## is about (the crate that goes, the hat on the wrong head), and no back or crate that fills it.

## Half the picture as tangents, and how much of it counts as inside.
const FOV: float = 46.0
const HIGH: float = 0.4245
const WIDE: float = 0.566
const EDGE: float = 0.84
## The camera zooms in until the heads and the thing itself fill the picture, up to here (degrees).
const CLOSEST: float = 19.0
const AIR: float = 1.12
## Half a head with its hat, and half of a thing (m).
const HEAD_ROOM: float = 0.68
const THING_ROOM: float = 0.4
const TALL: float = 0.97
## A neighbour so near belongs into the picture of an accident (m).
const NEIGHBOUR: float = 2.4
## Distances to try: of a face or two, and of the whole boat (m).
const NEAR: PackedFloat32Array = [2.3, 2.9, 3.6, 4.4]
const FAR: PackedFloat32Array = [4.6, 5.8]
const WITH_GUEST: PackedFloat32Array = [2.6, 3.4, 4.4, 5.4]
const WAYS: int = 14
const LIFTS: PackedFloat32Array = [0.1, 0.35, 0.7]
## How much a face has to look at the camera: whoever it happened to, and whoever did it.
const FRONT: float = 0.42
const PROFILE: float = 0.2
## Sizes of what gets in the way (m), and the widest (as a tangent) that may stand in a picture.
const CRATE: float = 0.62
const HEAD: float = 0.5
const RIDER: float = 0.35
## How much of the picture may be crates in front of the people, and what each bit of it costs.
const CLUTTER: float = 0.2
const CLUTTER_COSTS: float = 2.0
## How far a horn in an ear may point at the camera or away from it.
const ALONG: float = 0.7
const FILLS: float = 0.3
const TOO_CLOSE: float = 0.34
const HAND: float = 0.24
## The hair and the hat of somebody else, and what a face behind them costs.
const FIST: float = 0.2
const HAIR: float = 0.85
const HAIR_COSTS: float = 0.7
const BRIDGE: float = 2.2
## From where to where its stones reach (m over the water).
const STONES: Vector2 = Vector2(2.5, 5.0)
## Room around a face for whoever makes the trouble, and how much of a profile they show.
const BODY: float = 0.75
const GUEST_PROFILE: float = 0.05
## Seen more from above than this, a face is behind the brim of its own hat.
const UNDER_BRIM: float = 0.5
## So much of the way from a face to a guest far away belongs to the picture (m).
const ROOM: float = 1.5
const GUEST_ALONG: float = 1.3


class Place:
	extends RefCounted

	var from: Vector3 = Vector3.ZERO
	var at: Vector3 = Vector3.ZERO
	var worth: float = -INF
	## How wide the camera is open (degrees), and how much of the height the biggest face fills.
	var fov: float = FOV
	var face: float = 0.0
	## The one it is about is seen from the front with nobody else's hat before the face.
	var is_clean: bool = false
	## A face can be read: that one, or two of the crew in a picture of all of them.
	var has_face: bool = false


var _river: River
var _people: Array[CharacterModel] = []
var _crates: PackedVector3Array = PackedVector3Array()
var _riders: PackedVector3Array = PackedVector3Array()
## What the picture is about besides faces: a point that has to be in it, INF for nothing.
var _thing: Vector3 = Vector3.INF
var _thing_crate: int = -1
## Whoever makes the trouble the picture is about, INF for nobody. May be far behind the faces.
var _guest: Vector3 = Vector3.INF
## The way the guest looks, ZERO where it does not matter.
var _guest_look: Vector3 = Vector3.ZERO
## All who make trouble right now, to look around them.
var _bodies: PackedVector3Array = PackedVector3Array()


func begin(river: River) -> void:
	_river = river


## The best place for this moment as it looks now, null when there is no good one.
func find(incident: Incident, world: WorldView, crew: int) -> Place:
	_people.clear()
	for model: CharacterModel in world.everyone():
		if model.visible and model.is_inside_tree():
			_people.append(model)
	_crates = world.cargo.middles()
	_riders = world.cargo.riders()
	var all: Array[CharacterModel] = world.everyone()
	var victim: CharacterModel = _of(all, incident.who, crew)
	if victim == null or not victim.visible:
		return null
	var joker: CharacterModel = null
	if incident.by != incident.who:
		joker = _of(all, incident.by, crew)
	_guest = Vector3.INF
	_guest_look = Vector3.ZERO
	_bodies = world.guests.troubles.bodies()
	var guest: TroubleDefs.Kind = Incident.guest_of(incident.kind)
	if guest != TroubleDefs.Kind.NONE:
		var actor: TroubleActor = world.guests.troubles.find(guest)
		if actor == null:
			return null
		_guest = actor.spot()
		_guest_look = actor.look()
	if not Incident.names_someone(incident.kind):
		var close: Place = _close_picture(incident.kind, victim)
		return close if close != null else _group_picture()
	if not _find_thing(incident.kind, victim, joker, world.boat_root):
		return null
	return _portrait(incident.kind, victim, joker)


## Where the eyes of somebody are, and the way they look.
static func face_of(model: CharacterModel) -> Vector3:
	return _head_of(model) * Vector3(0.0, 0.0, -CharacterModel.HEAD.z)


static func look_of(model: CharacterModel) -> Vector3:
	return -_head_of(model).basis.z.normalized()


static func _head_of(model: CharacterModel) -> Transform3D:
	var head: Node3D = model.skull.get_parent()
	return head.global_transform


static func _of(all: Array[CharacterModel], slot: int, crew: int) -> CharacterModel:
	return all[slot] if slot >= 0 and slot < mini(crew, all.size()) else null


## False when the picture would come too late: the thing itself is not there any more.
func _find_thing(
	kind: Incident.Kind, victim: CharacterModel, joker: CharacterModel, boat: Node3D
) -> bool:
	_thing = Vector3.INF
	_thing_crate = -1
	if _guest.is_finite():
		# Room beside the face on the side where the guest is.
		_thing = face_of(victim) + (_guest - face_of(victim)).limit_length(ROOM)
	match kind:
		Incident.Kind.HEAD, Incident.Kind.PARCEL:
			_thing_crate = _crate_near(victim.crown(), 0.9)
			return _thing_crate >= 0
		Incident.Kind.HAT:
			_thing = joker.crown() + Vector3(0.0, 0.2, 0.0) if joker != null else Vector3.INF
			return joker != null
		Incident.Kind.TOSS:
			return victim.is_tossed()
		Incident.Kind.OVERBOARD:
			var least: float = 4.5
			for index: int in _crates.size():
				var away: float = _crates[index].distance_to(victim.crown())
				if absf(boat.to_local(_crates[index]).x) > 1.35 and away < least:
					least = away
					_thing_crate = index
			return _thing_crate >= 0
	return true


func _crate_near(point: Vector3, reach: float) -> int:
	var best: int = -1
	for index: int in _crates.size():
		if _crates[index].distance_to(point) < reach:
			reach = _crates[index].distance_to(point)
			best = index
	return best


## An accident of everybody told by two faces, or by one: a whole boat is six hats from far away.
func _close_picture(kind: Incident.Kind, victim: CharacterModel) -> Place:
	_thing = Vector3.INF
	_thing_crate = -1
	if _guest.is_finite():
		_thing = face_of(victim) + (_guest - face_of(victim)).limit_length(ROOM)
	var mate: CharacterModel = null
	var least: float = NEIGHBOUR
	for model: CharacterModel in _people:
		var away: float = face_of(model).distance_to(face_of(victim))
		if model != victim and away < least:
			least = away
			mate = model
	var found: Place = _portrait(kind, victim, mate) if mate != null else null
	return found if found != null else _portrait(kind, victim, null)


## Turns the camera to the middle of what counts and zooms in on it. faces: how many of the points
## are faces, they come first.
func _zoom(place: Place, points: PackedVector3Array, faces: int) -> void:
	var view: Transform3D = _view(place.from, place.at)
	var low: Vector2 = Vector2.INF
	var high: Vector2 = -Vector2.INF
	var nearest: float = INF
	for index: int in points.size():
		var seen: Vector3 = view * points[index]
		var deep: float = maxf(-seen.z, 0.5)
		var room: float = (HEAD_ROOM if index < faces else THING_ROOM) / deep
		var at: Vector2 = Vector2(seen.x, seen.y) / deep
		low = low.min(at - Vector2(room, room))
		high = high.max(at + Vector2(room, room))
		if index < faces:
			nearest = minf(nearest, deep)
	var middle: Vector2 = (low + high) * 0.5
	var away: float = place.from.distance_to(place.at)
	place.at = view.affine_inverse() * Vector3(middle.x * away, middle.y * away, -away)
	var half: float = maxf(high.y - low.y, (high.x - low.x) * HIGH / WIDE) * 0.5 * AIR
	place.fov = clampf(rad_to_deg(2.0 * atan(half)), CLOSEST, FOV)
	place.face = TALL / nearest / (2.0 * tan(deg_to_rad(place.fov) * 0.5))


func _portrait(kind: Incident.Kind, victim: CharacterModel, joker: CharacterModel) -> Place:
	var face: Vector3 = face_of(victim)
	var points: PackedVector3Array = [face]
	if joker != null:
		points.append(face_of(joker))
	if _thing_crate >= 0:
		points.append(_crates[_thing_crate])
	elif _thing.is_finite():
		points.append(_thing)
	var middle: Vector3 = Vector3.ZERO
	for point: Vector3 in points:
		middle += point / float(points.size())
	var best: Place = Place.new()
	for away: float in NEAR if not _guest.is_finite() else WITH_GUEST:
		for way: Vector3 in _ways():
			var from: Vector3 = middle + way * away
			var seen: float = look_of(victim).dot((from - face).normalized())
			var also: float = 1.0
			if joker != null:
				also = look_of(joker).dot((from - points[1]).normalized())
			if seen < FRONT or also < PROFILE or not _stands_free(from):
				continue
			var worth: float = seen + 0.5 * also - 0.12 * away - 0.5 * way.y
			if joker != null:
				# From the side of what goes on between the two, or one hides the other.
				var along: float = absf(way.dot((points[1] - face).normalized()))
				worth -= 0.6 * along
				if kind == Incident.Kind.EAR and along > ALONG:
					continue
			if _guest.is_finite():
				# A guest from behind is a back: from the side, as with a friend.
				worth -= GUEST_ALONG * maxf(way.dot((_guest - face).normalized()), 0.0)
			if worth <= best.worth or not _shows(from, middle, points, victim, joker):
				continue
			var clutter: float = _clutter(_view(from, middle), away, victim, joker)
			worth -= CLUTTER_COSTS * clutter
			if not is_clean(victim, from):
				worth -= HAIR_COSTS
			if clutter < CLUTTER and worth > best.worth:
				best.from = from
				best.at = middle
				best.worth = worth
	if best.worth == -INF:
		return null
	_zoom(best, points, 1 if joker == null else 2)
	best.is_clean = is_clean(victim, best.from)
	best.has_face = best.is_clean
	return best


## Nobody else comes near the line from the camera to this face, and the face looks this way.
func is_clean(model: CharacterModel, from: Vector3) -> bool:
	var face: Vector3 = face_of(model)
	if look_of(model).dot((from - face).normalized()) < FRONT:
		return false
	# Nobody can read a face that stands on its head, or one behind a bridge or the own arms.
	if _head_of(model).basis.y.normalized().y < 0.0:
		return false
	if _is_past_a_bridge(face, from):
		return false
	for part: Vector3 in model.sleeves():
		if _is_between(part, FIST, face, from):
			return false
	for other: CharacterModel in _people:
		if other == model:
			continue
		for low: float in [0.0, 0.55]:
			if _is_between(other.crown() - Vector3(0.0, low, 0.0), HAIR, face, from):
				return false
	for body: Vector3 in _bodies:
		if _is_between(body, BODY, face, from):
			return false
	return true


## The boat with as many faces as there are, two at least when two are aboard.
func _group_picture() -> Place:
	_thing_crate = -1
	var middle: Vector3 = Vector3.ZERO
	for model: CharacterModel in _people:
		middle += face_of(model) / float(_people.size())
	var best: Place = Place.new()
	for away: float in FAR:
		for way: Vector3 in _ways():
			var from: Vector3 = middle + way * away
			if not _stands_free(from):
				continue
			var view: Transform3D = _view(from, middle)
			if _guest.is_finite() and not _sees_guest(view, from):
				continue
			var faces: int = 0
			var worth: float = -0.05 * away - 0.2 * way.y
			for model: CharacterModel in _people:
				var seen: float = look_of(model).dot((from - face_of(model)).normalized())
				if seen < FRONT or not _is_inside(view * face_of(model)):
					continue
				if not _is_hidden(face_of(model), from, model):
					faces += 1
					worth += seen
			if faces < mini(2, _people.size()) or worth <= best.worth:
				continue
			if not _is_full(view, null, null) and _clutter(view, away, null, null) < CLUTTER:
				best.from = from
				best.at = middle
				best.worth = worth
	if best.worth == -INF:
		return null
	var seen_faces: PackedVector3Array = PackedVector3Array()
	for model: CharacterModel in _people:
		if _is_inside(_view(best.from, best.at) * face_of(model)):
			seen_faces.append(face_of(model))
	var count: int = seen_faces.size()
	if _guest.is_finite():
		seen_faces.append(_guest)
	_zoom(best, seen_faces, count)
	best.has_face = true
	return best


func _shows(
	from: Vector3,
	at: Vector3,
	points: PackedVector3Array,
	victim: CharacterModel,
	joker: CharacterModel
) -> bool:
	var view: Transform3D = _view(from, at)
	for point: Vector3 in points:
		if not _is_inside(view * point):
			return false
	if _guest.is_finite() and not _sees_guest(view, from):
		return false
	if not _is_whole(view, victim) or (joker != null and not _is_whole(view, joker)):
		return false
	if _is_behind_itself(victim, from) or (joker != null and _is_behind_itself(joker, from)):
		return false
	if _is_hidden(points[0], from, victim):
		return false
	if _is_hidden(points[0] - Vector3(0.0, 0.25, 0.0), from, victim):
		return false
	if joker != null and _is_hidden(points[1], from, joker):
		return false
	return not _is_full(view, victim, joker)


## The one who makes the trouble is in the picture and not behind somebody.
func _sees_guest(view: Transform3D, from: Vector3) -> bool:
	if not _is_inside(view * _guest):
		return false
	# From behind it could be anybody.
	if _guest_look != Vector3.ZERO:
		if _guest_look.dot((from - _guest).normalized()) < GUEST_PROFILE:
			return false
	for index: int in _crates.size():
		if _is_between(_crates[index], CRATE * 0.8, _guest, from):
			return false
	for model: CharacterModel in _people:
		for low: float in [0.0, 0.55, 1.2]:
			if _is_between(model.crown() - Vector3(0.0, low, 0.0), HEAD, _guest, from):
				return false
	return true


## Directions to look from, all around and from three heights.
static func _ways() -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	for lift: float in LIFTS:
		for turn: int in WAYS:
			var angle: float = TAU * float(turn) / float(WAYS)
			found.append(Vector3(sin(angle), lift, cos(angle)).normalized())
	return found


## The whole head is in the picture and not cut by its edge.
static func _is_whole(view: Transform3D, model: CharacterModel) -> bool:
	var head: Vector3 = view * (model.crown() - Vector3(0.0, 0.4, 0.0))
	var side: float = -head.z * 0.97
	return head.z < -0.9 and absf(head.x) + 0.45 < WIDE * side and absf(head.y) + 0.5 < HIGH * side


static func _is_inside(point: Vector3) -> bool:
	if point.z > -0.9:
		return false
	return absf(point.x / point.z) < WIDE * EDGE and absf(point.y / point.z) < HIGH * EDGE


static func _view(from: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis(), from).looking_at(at).affine_inverse()


## The part of the picture that is crates and other people nearer than what it is about.
func _clutter(
	view: Transform3D, away: float, victim: CharacterModel, joker: CharacterModel
) -> float:
	var part: float = 0.0
	for index: int in _crates.size():
		if index != _thing_crate:
			part += _share(view * _crates[index], CRATE, away)
	if victim == null:
		return part
	for model: CharacterModel in _people:
		if model != victim and model != joker:
			part += 1.5 * _share(view * (model.crown() - Vector3(0.0, 0.5, 0.0)), HEAD, away)
	return part


## How much of the picture something covers when it stands before the middle of it.
static func _share(point: Vector3, radius: float, away: float) -> float:
	if point.z > -0.3 or -point.z > away - 0.3:
		return 0.0
	var at: Vector2 = Vector2(point.x, point.y) / -point.z
	var size: float = radius / -point.z
	var wide: float = minf(at.x + size, WIDE) - maxf(at.x - size, -WIDE)
	var high: float = minf(at.y + size, HIGH) - maxf(at.y - size, -HIGH)
	return maxf(wide, 0.0) * maxf(high, 0.0) / (4.0 * WIDE * HIGH)


## The own hand or the own hat before the face.
static func _is_behind_itself(model: CharacterModel, from: Vector3) -> bool:
	var face: Vector3 = face_of(model)
	if _head_of(model).basis.y.normalized().dot((from - face).normalized()) > UNDER_BRIM:
		return true
	for hand: Vector3 in model.hands():
		if _is_between(hand, HAND, face, from):
			return true
	return false


## A crate, a head or a chest between a face and the camera.
func _is_hidden(face: Vector3, from: Vector3, owner: CharacterModel) -> bool:
	for index: int in _crates.size():
		if index != _thing_crate and _is_between(_crates[index], CRATE, face, from):
			return true
	for rider: Vector3 in _riders:
		if _is_between(rider, RIDER, face, from):
			return true
	for body: Vector3 in _bodies:
		if _is_between(body, HEAD, face, from):
			return true
	for model: CharacterModel in _people:
		if model == owner:
			continue
		var head: Vector3 = model.crown() - Vector3(0.0, 0.55, 0.0)
		if _is_between(head, HEAD, face, from):
			return true
		if _is_between(head - Vector3(0.0, 0.75, 0.0), HEAD, face, from):
			return true
		# The brim of a hat.
		if _is_between(model.crown(), HEAD, face, from):
			return true
	return false


static func _is_between(thing: Vector3, radius: float, face: Vector3, from: Vector3) -> bool:
	return Geometry3D.get_closest_point_to_segment(thing, face, from).distance_to(thing) < radius


## True when something stands so close to the camera that there is little else in the picture.
func _is_full(view: Transform3D, victim: CharacterModel, joker: CharacterModel) -> bool:
	for index: int in _crates.size():
		if _fills(view * _crates[index], CRATE, FILLS if index != _thing_crate else TOO_CLOSE):
			return true
	for body: Vector3 in _bodies:
		if _fills(view * body, HEAD, TOO_CLOSE):
			return true
	for model: CharacterModel in _people:
		var is_shown: bool = model == victim or model == joker
		var head: Vector3 = view * (model.crown() - Vector3(0.0, 0.45, 0.0))
		if _fills(head, HEAD, TOO_CLOSE if is_shown else FILLS * 0.8):
			return true
	return false


static func _fills(point: Vector3, radius: float, most: float) -> bool:
	if point.length() < radius + 0.35:
		return true
	if point.z > -0.05:
		return false
	var size: float = radius / -point.z
	var is_in: bool = (
		absf(point.x / point.z) - size < WIDE and absf(point.y / point.z) - size < HIGH
	)
	return is_in and size > most


## The stones of a bridge stand between the camera and the face.
func _is_past_a_bridge(face: Vector3, from: Vector3) -> bool:
	if _river == null:
		return false
	for step: int in 13:
		var at: Vector3 = face.lerp(from, float(step) / 12.0)
		for bridge: float in _river.bridges:
			var high: float = at.y - RiverScenery.surface_height(_river, bridge)
			if absf(bridge + at.z) < BRIDGE and high > STONES.x and high < STONES.y:
				return true
	return false


## Over the water between the banks, and not inside of a bridge.
func _stands_free(from: Vector3) -> bool:
	if _river == null:
		return true
	var y: float = -from.z
	if from.y < RiverScenery.surface_height(_river, y) + 0.5:
		return false
	if absf(from.x - _river.center_at(y)) > _river.half_width_at(y) + 1.0:
		return false
	for bridge: float in _river.bridges:
		if absf(bridge - y) < BRIDGE:
			return false
	return true
