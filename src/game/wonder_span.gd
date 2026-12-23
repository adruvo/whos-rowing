class_name WonderSpan
extends LegWonder
## The wonders that go over the river or stand on both banks: a gate that closes behind the boat,
## a mine cart, a keyhole, the bones of something big, two kings, a train that hangs in the air, and
## the sign at the longest drop.

const PLAYS: PackedStringArray = [
	"gate",
	"cart",
	"keyhole",
	"bones",
	"kings",
	"train",
	"drop",
]


func _build() -> void:
	var rock: Color = _scenery.palette[5]
	match id:
		"gate":
			_add(SpanKit.gate.bind(_half))
			_add(SpanKit.grille.bind(_half))
		"cart":
			_add(SpanKit.trestle.bind(_half))
			_add(SpanKit.cart)
		"keyhole":
			_add(SpanKit.keyhole.bind(_half, rock))
			_add(SpanKit.key).position = Vector3(0.0, 15.4, 0.0)
		"bones":
			_add(SpanKit.ribs.bind(_half))
			var skull: Node3D = _add(SpanKit.skull, _on_bank(5.5, -13.0, 0.5))
			_add(SpanKit.jaw, Transform3D.IDENTITY, skull).position = Vector3(0.0, 1.7, 0.0)
		"kings":
			for side: float in TWIN:
				var body: Node3D = _add(SpanKit.king.bind(side), _on_bank(2.0, 0.0, 0.0, side))
				body.scale = Vector3.ONE * 0.86
				_add(SpanKit.king_head, Transform3D.IDENTITY, body).position = Vector3(0, 9.0, 0)
		"train":
			_add(SpanKit.viaduct.bind(_half))
			_add(SpanKit.engine)
			_add(SpanKit.coach)
		"drop":
			_build_drop()


func _pose(boat: Vector3, ahead: float) -> void:
	match id:
		"gate":
			_play_gate(ahead)
		"cart":
			_play_cart()
		"keyhole":
			_parts[1].rotation = Vector3(0.1 * sin(_time * 1.1), 0.5 * sin(_time * 0.5), 0.0)
			if _cue(0, 0.8):
				sounded.emit(&"coin", 0.2)
		"bones":
			_play_bones()
		"kings":
			_play_kings(boat)
		"train":
			_play_train()


## The highest fall of all: a sign that warns, too late, and a rainbow over the pool.
func _build_drop() -> void:
	for side: float in TWIN:
		_add(SpanKit.sign_board, _on_bank(1.6, -15.0, 0.9, side)).scale = Vector3.ONE * 1.15
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pool: float = -RiverScenery.LONG_DROP
	var parts: int = 28
	for part: int in parts:
		var corners: Array[Vector3] = []
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var turn: float = PI * float(part + corner.y) / float(parts)
			var wide: float = _half + 3.5 + 2.6 * float(corner.x)
			corners.append(Vector3(cos(turn) * wide, pool + sin(turn) * (wide + 5.0), -17.0))
		var uvs: PackedVector2Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for index: int in [0, 1, 2, 0, 2, 3]:
			var along: float = (float(part) + uvs[index].y) / float(parts)
			tool.set_uv(Vector2(1.0 - uvs[index].x, along))
			tool.add_vertex(corners[index])
	_root.add_child(_airy(tool, WonderKit.air(1, Color.WHITE, 0.42)))


## The grille hangs over the boat, shivers, and comes down right behind it: no way back.
func _play_gate(ahead: float) -> void:
	var behind: bool = _age >= 0.0 and ahead < -6.5
	if behind and _done & 1 == 0:
		_done |= 1
		_age = 0.0
		sounded.emit(&"chain", 0.05)
	var fall: float = clampf(_age / 0.55, 0.0, 1.0) if _done & 1 != 0 else 0.0
	_parts[1].position.y = lerpf(SpanKit.CLEAR - 0.2, -1.4, fall * fall)
	if _done & 1 == 0 and _age >= 0.0:
		_parts[1].position.y += 0.03 * sin(_time * 34.0)
	if _done & 1 != 0 and _cue(1, 0.55):
		sounded.emit(&"thunk_big", 0.05)
		sounded.emit(&"splash_big", 0.05)
		for side: float in [-0.6, 0.0, 0.6]:
			_splash(_root.position + Vector3(side * _half, 0.0, 0.0), 2.0)


func _play_cart() -> void:
	var cart: Node3D = _parts[1]
	var t: float = clampf((_age - 0.9) / 2.6, 0.0, 1.0)
	var out: float = _half + 13.0
	cart.visible = t > 0.0 and t < 1.0
	cart.position = Vector3(-_side * lerpf(out, -out, t), SpanKit.CLEAR + 1.05, 0.0)
	cart.position.y += 0.1 * absf(sin(_time * 19.0))
	cart.rotation = Vector3(0.1 * sin(_time * 13.0), 0.0 if _side > 0.0 else PI, 0.0)
	if _cue(0, 0.8):
		sounded.emit(&"cart", 0.03)
	if _cue(1, 1.5):
		sounded.emit(&"scream", 0.12)
	if t > 0.45 and _done & 4 == 0:
		_done |= 4
		_splash(_root.position + Vector3(cart.position.x, 0.0, 0.5), 0.9)
		sounded.emit(&"plop", 0.1)


func _play_bones() -> void:
	var chatter: float = 0.0
	if _age > 1.2 and _age < 3.2:
		chatter = absf(sin(_age * 15.0))
	_parts[2].rotation.z = -0.34 * chatter - 0.05
	for clack: int in 4:
		if _cue(clack, 1.25 + 0.42 * float(clack)):
			sounded.emit(&"clack", 0.1)


## They look at each other over the river, then down at who dares to pass, then at each other.
func _play_kings(boat: Vector3) -> void:
	var down: float = smoothstep(0.4, 1.8, _age) * (1.0 - smoothstep(8.0, 10.0, _age))
	for index: int in 2:
		var body: Node3D = _parts[index * 2]
		var head: Node3D = _parts[index * 2 + 1]
		var way: Vector3 = body.transform.affine_inverse() * (boat - _root.position) - head.position
		var turn: float = clampf(atan2(-way.z, way.x), -1.3, 1.3)
		head.rotation = Vector3(0.0, turn * down, -0.5 * down)
	if _cue(0, 0.5):
		sounded.emit(&"stone", 0.04)


## The engine leans out a little further with every boat that comes by, and holds on.
func _play_train() -> void:
	var slip: float = smoothstep(0.8, 1.2, _age) * 0.5 + smoothstep(2.6, 2.9, _age) * 0.5
	var sway: float = (
		0.03 * sin(_time * 1.7) + 0.05 * sin(_time * 9.0) * float(_age > 0.8 and _age < 3.4)
	)
	var side: float = -1.0
	var edge: Vector3 = Vector3(side * (_half - 2.4), 11.5, 0.0)
	var engine: Node3D = _parts[1]
	engine.rotation = Vector3(0.0, 0.0, -0.62 - 0.2 * slip + sway)
	engine.position = edge + Vector3(0.4 + 0.5 * slip, -0.2, 0.0)
	_parts[2].position = Vector3(side * (_half + 2.4) + 0.5 * slip, 11.5, 0.0)
	_parts[2].rotation = Vector3(0.0, 0.0, -0.05 + sway * 0.3)
	if _cue(0, 0.7) or _cue(1, 2.6):
		sounded.emit(&"creak_a", 0.05)
	if _cue(2, 1.3):
		sounded.emit(&"horn", 0.02)
	if _cue(3, 3.0):
		_splash(_root.position + Vector3(edge.x + 4.0, 0.0, 0.6), 1.2)
		sounded.emit(&"splash_mid", 0.1)
