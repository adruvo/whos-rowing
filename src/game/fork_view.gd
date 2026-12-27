class_name ForkView
extends Node3D
## What moves around the islands and on the piers: the signposts and how they fall, the gate, the
## wheel and the miller, the buoys of the smugglers, the light at the bow in the cave, the people
## who wait for a parcel, and the ring where a crate will come down. It reads snapshots.

## The lamp burns too faintly to see for the first pictures of a leg with a cave: the graphics card
## learns to paint in its light behind the curtain, not in a halt at the mouth of the cave.
const REHEARSAL: int = 30
const FALL_SECONDS: float = 1.1
## Metres of the boat past the post, from open to folded.
const FOLD: Vector2 = Vector2(-7.0, -1.0)
const GATE_RISE: float = 3.3
## How wide the gate opens for the eye (Veil).
const GATE_VEIL: float = 1.3
const LAMP: Color = Color("ffd98a")
const RING: Color = Color("fff9ec")
const RING_GOOD: Color = Color("7dff8a")
## So near (m) to somebody who can catch the ring turns green.
const GOOD: float = 1.9

## The player at this screen, -1 for nobody.
var own: int = -1
## The jugglers of the circus are aboard.
var is_juggled: bool = false

var _river: River
var _posts: Array[Node3D] = []
var _falls: PackedFloat32Array = PackedFloat32Array()
var _gates: Dictionary[int, Node3D] = {}
var _wheels: Dictionary[int, Node3D] = {}
var _millers: Dictionary[int, Node3D] = {}
var _snores: Dictionary[int, Label3D] = {}
var _buoys: Dictionary[int, Node3D] = {}
var _clients: Array[PierClient] = []
var _lamp: OmniLight3D = OmniLight3D.new()
var _rehearsal: int = 0
var _lantern: MeshInstance3D
var _ring: MeshInstance3D
var _ring_paint: StandardMaterial3D = StandardMaterial3D.new()
var _time: float = 0.0


func _init() -> void:
	_lamp.light_color = LAMP
	_lamp.omni_range = 26.0
	_lamp.shadow_enabled = false
	_lamp.visible = false
	add_child(_lamp)
	_lantern = MeshKit.kept(["bow lantern"], _build_lantern, false)
	_lantern.visible = false
	add_child(_lantern)
	_ring_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_paint.disable_fog = true
	_ring_paint.no_depth_test = true
	_ring_paint.render_priority = 6
	_ring = MeshKit.kept(["throw ring"], _build_ring, false)
	_ring.material_override = _ring_paint
	_ring.visible = false
	add_child(_ring)


static func _build_lantern(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3(0.0, 0.0, 0.0), 0.2, 0.25, 0.42, 8, ForkKit.LIGHT)
	MeshKit.prism(tool, Vector3(0.0, 0.42, 0.0), 0.33, 0.05, 0.22, 8, Color("c8503c"))
	MeshKit.prism(tool, Vector3(0.0, -0.1, 0.0), 0.28, 0.28, 0.1, 8, Color("c8503c"))


static func _build_ring(tool: SurfaceTool) -> void:
	for step: int in 28:
		var turn: Basis = Basis(Vector3.UP, TAU * float(step) / 28.0)
		if step % 4 != 3:
			MeshKit.box(
				tool, turn * Vector3(0.0, 0.0, 1.15), Vector3(0.27, 0.04, 0.2), Color.WHITE, turn
			)
	for step: int in 2:
		MeshKit.box(
			tool,
			Vector3.ZERO,
			Vector3(0.7, 0.04, 0.14),
			Color.WHITE,
			Basis(Vector3.UP, PI * 0.5 * float(step))
		)


func build(river: River) -> void:
	_river = river
	for list: Array in [_posts, _clients, _gates.values(), _wheels.values(), _buoys.values()]:
		for node: Node3D in list:
			node.queue_free()
	for node: Node3D in _millers.values():
		node.queue_free()
	_posts.clear()
	_clients.clear()
	_gates.clear()
	_wheels.clear()
	_buoys.clear()
	_millers.clear()
	_snores.clear()
	_rehearsal = 0
	for fork: RiverFork in river.forks:
		if fork.side_of(RiverFork.Arm.CAVE) != 0:
			_rehearsal = REHEARSAL
	_falls.resize(river.forks.size())
	_falls.fill(0.0)
	for index: int in river.forks.size():
		_post(river.forks[index])
		var side: int = river.forks[index].side_of(RiverFork.Arm.MILL)
		if side != 0:
			_mill(index, side)
	for index: int in river.piers.size():
		var client: PierClient = PierClient.new()
		add_child(client)
		client.build(river, index)
		_clients.append(client)


func _post(fork: RiverFork) -> void:
	var root: Node3D = Node3D.new()
	root.position = RiverScenery.to_world(_river, ForkGen.tip_of(_river, fork))
	root.add_child(MeshKit.kept(["fork post"], ForkKit.post))
	for side: float in [-1.0, 1.0]:
		var arm: RiverFork.Arm = fork.arm(roundi(side))
		var board: MeshInstance3D = MeshKit.kept(
			["fork picture", side, arm], ForkKit.picture.bind(side, arm)
		)
		root.add_child(board)
	add_child(root)
	_posts.append(root)


func _mill(index: int, side: int) -> void:
	var fork: RiverFork = _river.forks[index]
	var y: float = fork.gate_y()
	var bank: float = _river.center_at(y) + float(side) * _river.half_width_at(y)
	var half: float = RiverFork.HALF[RiverFork.Arm.MILL]
	var water: float = RiverScenery.surface_height(_river, y)
	var gate: Node3D = MeshKit.kept(["mill gate"], ForkKit.gate.bind(half))
	gate.position = Vector3(bank - float(side) * half, water, -y)
	add_child(gate)
	# It hangs over the crew for a moment when the boat has passed.
	Veil.cover(gate, GATE_VEIL)
	_gates[index] = gate
	var wheel: Node3D = MeshKit.kept(["mill wheel"], ForkKit.wheel)
	wheel.position = Vector3(bank + float(side) * 0.4, water + 1.9, -y + 3.2)
	add_child(wheel)
	_wheels[index] = wheel
	var miller: Node3D = ActFigures.part("villager", Color("f4f0e4"))
	miller.scale = Vector3.ONE * 1.5
	miller.position = Vector3(bank + float(side) * 1.2, water + 4.3, -y - 1.1)
	miller.rotation.y = float(side) * PI * 0.35 + PI
	for way: float in [-1.0, 1.0]:
		var arm: Node3D = ActFigures.part("arm")
		arm.position = Vector3(way * 0.27, 0.5, 0.0)
		miller.add_child(arm)
	add_child(miller)
	_millers[index] = miller
	var snore: Label3D = Label3D.new()
	snore.font = CrateModel.FONT
	snore.font_size = 96
	snore.pixel_size = 0.011
	snore.outline_size = 26
	snore.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	snore.position = Vector3(0.0, 1.9, 0.0)
	miller.add_child(snore)
	_snores[index] = snore


func update(snapshot: LegSnapshot, boat: Node3D, delta: float) -> void:
	if _river == null:
		return
	_time += delta
	for index: int in _posts.size():
		_tilt(index, ArmSim.is_fallen_in(snapshot.arms, index), delta)
		_fold(_posts[index], boat.position.z)
	for index: int in _gates:
		_turn(index, snapshot, delta)
	for client: PierClient in _clients:
		client.update(snapshot, boat.position, delta)
	_tie_up(snapshot)
	_light(snapshot, boat, delta)
	_show_ring(snapshot, boat)


## The boards swing back like doors when the boat is at the post: read by then, and otherwise they
## would stand between the camera and the crew.
static func _fold(post: Node3D, boat_z: float) -> void:
	var gone: float = smoothstep(FOLD.x, FOLD.y, post.position.z - boat_z)
	(post.get_child(1) as Node3D).rotation.y = -1.45 * gone
	(post.get_child(2) as Node3D).rotation.y = 1.45 * gone


## The post leans over and lies down on the sand, once.
func _tilt(index: int, is_down: bool, delta: float) -> void:
	_falls[index] = move_toward(_falls[index], 1.0 if is_down else 0.0, delta / FALL_SECONDS)
	var part: float = _falls[index]
	var lean: float = 1.36 * part * part
	_posts[index].rotation = Vector3(-lean, 0.0, 0.22 * part)


func _turn(index: int, snapshot: LegSnapshot, delta: float) -> void:
	var fork: RiverFork = _river.forks[index]
	var is_here: bool = absf(snapshot.boat_position.y - fork.gate_y()) < 60.0
	var gate: float = ArmSim.gate_in(snapshot.arms) if is_here else 0.0
	var water: float = RiverScenery.surface_height(_river, fork.gate_y())
	var node: Node3D = _gates[index]
	node.position.y = lerpf(node.position.y, water + gate * GATE_RISE, minf(delta * 8.0, 1.0))
	_wheels[index].rotation.x -= delta * (0.35 + 1.6 * gate)
	var is_awake: bool = is_here and ArmSim.is_awake_in(snapshot.arms)
	var miller: Node3D = _millers[index]
	var nod: float = 0.0 if is_awake else 0.42 + 0.08 * sin(_time * 1.6)
	miller.rotation.x = lerpf(miller.rotation.x, -nod, minf(delta * 7.0, 1.0))
	for arm: int in 2:
		var up: float = 2.5 + 0.4 * sin(_time * 12.0 + float(arm)) if is_awake else 0.9
		var node_arm: Node3D = miller.get_child(arm)
		node_arm.basis = Basis.from_euler(Vector3(PI - up, 0.0, 0.0))
	var snore: Label3D = _snores[index]
	var step: int = int(_time * 1.3) % 3 + 1
	snore.text = "!" if is_awake else "Z".repeat(step)
	snore.modulate = Color("ffcf3f") if is_awake else Color("dfe9f6")


## A buoy beside every crate that still hangs on one.
func _tie_up(snapshot: LegSnapshot) -> void:
	for id: int in snapshot.crate_zone.size():
		var at: Vector2 = snapshot.boat_position + snapshot.crate_position[id]
		var hangs: bool = snapshot.crate_zone[id] == CrateState.Zone.MOORED
		hangs = hangs and _river.arm_at(at) != RiverFork.Arm.MILL
		if hangs and not _buoys.has(id):
			_buoys[id] = MeshKit.kept(["smuggler buoy"], ForkKit.buoy)
			add_child(_buoys[id])
			_buoys[id].position = RiverScenery.to_world(_river, at)
		if _buoys.has(id):
			var sway: float = 0.0 if Juice.reduced_motion else sin(_time * 2.0 + float(id))
			_buoys[id].rotation.z = 0.07 * sway


## Who stands at the bow of a boat in the dark has the lantern.
func _light(snapshot: LegSnapshot, boat: Node3D, delta: float) -> void:
	var is_dark: bool = is_near_dark(_river, snapshot.boat_position)
	var holder: int = holder_of(snapshot) if is_dark else -1
	_lantern.visible = holder >= 0
	var wanted: float = 0.0
	if is_dark:
		wanted = 3.4 if holder >= 0 else 0.5
	_lamp.light_energy = lerpf(_lamp.light_energy, wanted, minf(delta * 3.0, 1.0))
	_lamp.visible = _lamp.light_energy > 0.02
	if _rehearsal > 0:
		_rehearsal -= 1
		_lamp.light_energy = maxf(_lamp.light_energy, 0.001)
		_lamp.visible = true
	var local: Vector3 = Vector3(0.0, 3.0, -3.4)
	if holder >= 0:
		var at: Vector2 = snapshot.player_position[holder]
		_lantern.position = boat.to_global(Vector3(at.x + 0.45, 2.75, -at.y - 0.3))
		local = Vector3(at.x, 3.3, -at.y - 1.6)
	_lamp.position = boat.to_global(local)


## The slot of whoever holds the light, -1 for nobody.
static func holder_of(snapshot: LegSnapshot) -> int:
	for slot: int in snapshot.player_state.size():
		var is_up: bool = snapshot.player_state[slot] == CrewMember.State.STANDING
		if is_up and CrewMotion.is_at_bow(snapshot.player_position[slot]):
			return slot
	return -1


static func is_near_dark(river: River, at: Vector2) -> bool:
	return river.is_dark(at) or river.is_dark(at + Vector2(0.0, 5.0))


## Where the crate in the own hands would come down now.
func _show_ring(snapshot: LegSnapshot, boat: Node3D) -> void:
	var charge: int = snapshot.player_charge[own] if own >= 0 and own < _slots(snapshot) else 0
	_ring.visible = charge > 0 and snapshot.phase == LegSim.Phase.RIVER
	if not _ring.visible:
		return
	var facing: Vector2 = Vector2(
		sin(snapshot.player_facing[own]), cos(snapshot.player_facing[own])
	)
	var distance: float = ThrowAim.reach(charge)
	var local: Vector2 = snapshot.player_position[own] + facing * distance
	if not CrewMotion.is_off_deck(local):
		_ring.position = boat.to_global(Vector3(local.x, BoatModel.DECK_Y + 0.1, -local.y))
		_ring_paint.albedo_color = RING
		return
	var heading: float = snapshot.boat_heading
	var right: Vector2 = Vector2(cos(heading), -sin(heading))
	var ahead: Vector2 = Vector2(sin(heading), cos(heading))
	var from: Vector2 = (
		snapshot.boat_position
		+ right * snapshot.player_position[own].x
		+ ahead * snapshot.player_position[own].y
	)
	var way: Vector2 = right * facing.x + ahead * facing.y
	var near: PackedVector2Array = ThrowAim.catchers(_river, from, snapshot.troubles)
	var goal: Vector2 = ThrowAim.goal(from, way, distance, snapshot.boat_velocity)
	goal = ThrowAim.helped(goal, near, is_juggled)
	var is_good: bool = false
	for catcher: Vector2 in near:
		is_good = is_good or goal.distance_to(catcher) < GOOD
	_ring.position = RiverScenery.to_world(_river, goal, 0.8 if is_good else 0.25)
	_ring_paint.albedo_color = RING_GOOD if is_good else RING


static func _slots(snapshot: LegSnapshot) -> int:
	return mini(snapshot.player_charge.size(), snapshot.player_state.size())
