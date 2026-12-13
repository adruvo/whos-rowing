extends RefCounted
## The rule of the marsh: a rower without the wisp must not see a stump behind the fog, not
## even as a silhouette. Draws the same frozen moment with and without the far stumps and
## compares the pictures. Used by --autoplay=fog.

## How many moments are compared.
const LOOKS: int = 3
## The positive control: stumps from here on must leave a trace.
const NEAR: float = 14.0

var _game: Game
## Where the last comparison found its strongest change.
var _strongest: Vector2i = Vector2i.ZERO


func _init(game: Game) -> void:
	_game = game


## Empty when the fog keeps its secret, else what went wrong. Looks at several moments with
## one stump just coming into sight and others still behind the fog. The near one is the
## proof that this check can see a stump at all.
func run() -> String:
	var air: RiverAir = _game.world.air
	var looks: int = 0
	var problem: String = _bank_problem()
	while looks < LOOKS and problem.is_empty():
		if not _game.voyage.leg.is_foggy() or air.sight() > 0.0:
			break
		if not _is_telling(air.environment.fog_depth_end):
			await _game.get_tree().process_frame
			continue
		looks += 1
		Engine.time_scale = 0.0
		problem = await _look(air)
		Engine.time_scale = 1.0
		await _game.get_tree().create_timer(0.35).timeout
	if looks == 0 and problem.is_empty():
		problem = "no moment with stumps in front of and behind the edge of the fog"
	return problem


## What the backdrop repeats as a silhouette has to stand beside the river.
func _bank_problem() -> String:
	var river: River = _game.voyage.leg.river
	var scenery: RiverScenery = _game.world.scenery
	for crowd: MultiMesh in [scenery.trees, scenery.fen.poles]:
		for index: int in crowd.instance_count:
			var at: Vector3 = crowd.get_instance_transform(index).origin
			if absf(at.x - river.center_at(-at.z)) <= river.half_width_at(-at.z):
				return "a silhouette stands in the river at %s" % at
	return ""


func _look(air: RiverAir) -> String:
	var wall: float = air.environment.fog_depth_end
	var problem: String = ""
	for layers: bool in [false, true]:
		# The view shows it again on every frame, so it has to leave the tree.
		if layers:
			air.add_child(air.backdrop)
		else:
			air.remove_child(air.backdrop)
		var full: Image = await _picture()
		var counts: PackedStringArray = PackedStringArray()
		# A stump is up to 2 m wide, so from 2 m behind the wall nothing may be left of it.
		for beyond: float in [wall + 2.0, wall, wall - 2.0, wall - 4.0, NEAR]:
			var kept: Dictionary = _hide_stumps(beyond)
			var seen: int = _difference(full, await _picture())
			var where: Vector2i = _strongest
			_restore(kept)
			if beyond > wall:
				# The same picture twice: what moves without any stump taken away.
				var noise: int = _difference(full, await _picture())
				counts.append("noise %d at %s" % [noise, _strongest])
			counts.append("%.1f m: %d at %s" % [beyond, seen, where])
			# Without the wall the engine's fog alone lets a little through. Only a reference.
			if layers and beyond > wall and (seen > 2 or kept.is_empty()):
				problem = "a stump behind the fog changes the picture by %d" % seen
			if beyond == NEAR and seen < 10:
				problem = "taking the near stumps away should change the picture"
		print(
			(
				"FOG layers=%s, wall %.1f m, strongest trace of the stumps from %s"
				% [layers, wall, ", ".join(counts)]
			)
		)
	return problem


## True when one stump is just coming out of the fog in front of the boat.
func _is_telling(wall: float) -> bool:
	var river: River = _game.voyage.leg.river
	var eye: Vector3 = _game.world.camera.global_position
	var near: bool = false
	var far: bool = false
	for rock: Vector3 in river.rocks:
		if river.fog_at(rock.y) < 0 or rock.y < _game.voyage.leg.boat.position.y:
			continue
		var away: float = RiverScenery.to_world(river, Vector2(rock.x, rock.y)).distance_to(eye)
		near = near or (away > NEAR and away < wall - 2.0)
		far = far or (away > wall + 2.0 and away < wall + 25.0)
	return near and far


func _picture() -> Image:
	for frame: int in 3:
		await RenderingServer.frame_post_draw
	return _game.get_viewport().get_texture().get_image()


## Takes away everything that stands at a stump farther than this from the camera.
func _hide_stumps(beyond: float) -> Dictionary:
	var kept: Dictionary = {}
	var river: River = _game.voyage.leg.river
	var eye: Vector3 = _game.world.camera.global_position
	for node: Node in _game.world.scenery.find_children("*", "MultiMeshInstance3D", true, false):
		var crowd: MultiMesh = (node as MultiMeshInstance3D).multimesh
		for index: int in crowd.instance_count:
			var place: Transform3D = crowd.get_instance_transform(index)
			if place.origin.distance_to(eye) < beyond:
				continue
			for rock: Vector3 in river.rocks:
				var at: Vector3 = RiverScenery.to_world(river, Vector2(rock.x, rock.y))
				if river.fog_at(rock.y) >= 0 and at.distance_to(place.origin) < 0.6:
					kept[[crowd, index]] = place
					crowd.set_instance_transform(index, place.scaled_local(Vector3.ONE * 0.001))
					break
	return kept


func _restore(kept: Dictionary) -> void:
	for key: Array in kept:
		var crowd: MultiMesh = key[0]
		var index: int = key[1]
		var place: Transform3D = kept[key]
		crowd.set_instance_transform(index, place)


## The strongest change of one color of one pixel, 0..255. The HUD stands still.
func _difference(one: Image, two: Image) -> int:
	var first: PackedByteArray = one.get_data()
	var second: PackedByteArray = two.get_data()
	var most: int = 0
	var place: int = 0
	for index: int in mini(first.size(), second.size()):
		var change: int = absi(first[index] - second[index])
		if change > most:
			most = change
			place = index
	var pixel: int = place / maxi(first.size() / (one.get_width() * one.get_height()), 1)
	_strongest = Vector2i(pixel % one.get_width(), pixel / one.get_width())
	return most
