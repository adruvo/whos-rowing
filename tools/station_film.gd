extends "res://tools/court_film.gd"
## Four players at the places of the boat (docs/stations.md), on the captain's screen. The other
## three are real guests of a session on this machine, bots hold the oars.
##
##   --places=0            the river
##   --leg=2               the leg (1)
##   --kits=racer,fisher --step=3
##   --hold=tiller,pump,pole,cargo   who stands where all the time, by slot, "row" for the bench.
##                         Without it everybody goes where the river wants them
##   --at=60               begins so far down the river (m)
##   --seconds=20 --every=3   how long to film and a picture every so many frames
##   --close=1             the camera beside the boat, -1 on the other side, without the HUD
##   --water=0.3 --hull=50  so much water in the boat, and the hull
## Run with --fixed-fps 30. Pictures in out/places<suffix>.


## Goes to one place and stays there.
class Holder:
	extends AutoPilot

	var place: Station.Job = Station.Job.NONE

	func step(leg: LegSim) -> PlayerInput:
		if place == Station.Job.NONE:
			places.is_off = true
			return super(leg)
		var me: CrewMember = leg.crew.members[slot]
		if leg.phase != LegSim.Phase.RIVER or me.state == CrewMember.State.SWIMMING:
			return super(leg)
		input.row = 1.0
		input.back = 0.0
		input.move = Vector2.ZERO
		if me.state == CrewMember.State.SEATED:
			input.row = 0.0
			if leg.tick % 8 == 0:
				input.press_interact()
			return input
		var way: Vector2 = Station.spot_of(place) - me.position
		if place == Station.Job.CARGO:
			way = Vector2(-1.0, 0.3) - me.position
		if way.length() > 0.25:
			input.row = 0.0
			var world: Vector2 = leg.boat.right() * way.x + leg.boat.forward() * way.y
			input.move = Vector2(world.x, -world.y).limit_length(1.0)
		elif place == Station.Job.TILLER:
			input.move.x = clampf(leg.steer_hint() * 1.5, -1.0, 1.0)
		return input


func _folder() -> String:
	return "places"


func _run() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	_river = DevTools.argument(words, "--places").to_int()
	await _wait(1.0)
	GameSession.seed_value = 4242
	await _gather(4)
	var kits: String = DevTools.argument(words, "--kits")
	GameSession.kits = KitDefs.pair(kits.split(",") if not kits.is_empty() else KitDefs.FIRST)
	SceneRouter.go_to_game()
	await _expect_scene("Game")
	await _until(func() -> bool: return _game() != null and _game().voyage != null, 30.0)
	if _failed:
		return
	var game: Game = _game()
	Settings.set_whose_fault(false)
	game.voyage.leg_index = maxi(DevTools.argument(words, "--leg").to_int(), 1)
	for id: String in KitDefs.packed(game.voyage.upgrades):
		game.voyage.upgrades[id] = clampi(DevTools.argument(words, "--step").to_int(), 1, 3)
	game.voyage.start_leg()
	game.play_leg_again()
	var hold: PackedStringArray = DevTools.argument(words, "--hold").to_upper().split(",")
	for slot: int in 4:
		var pilot: AutoPilot = AutoPilot.new(slot, 7 + slot, 0.1)
		if hold.size() == 4:
			var holder: Holder = Holder.new(slot, 7 + slot, 0.1)
			holder.place = maxi(Station.Job.keys().find(hold[slot]), 0) as Station.Job
			pilot = holder
		game.pilots[slot] = pilot
	var leg: LegSim = game.voyage.leg
	await _until(func() -> bool: return leg.phase == LegSim.Phase.RIVER, 60.0)
	var from: float = DevTools.argument(words, "--at").to_float()
	if from > 0.0:
		leg.boat.position = Vector2(leg.river.lane_x_at(from), from)
	leg.bilge.level = DevTools.argument(words, "--water").to_float()
	var hull: String = DevTools.argument(words, "--hull")
	if not hull.is_empty():
		leg.boat.hull = hull.to_float()
	await _film(game, words)


func _film(game: Game, words: PackedStringArray) -> void:
	var camera: Camera3D = null
	if not DevTools.argument(words, "--close").is_empty():
		camera = Camera3D.new()
		camera.fov = 40.0
		game.world.add_child(camera)
		camera.make_current()
	var every: String = DevTools.argument(words, "--every")
	_every = every.to_int() if not every.is_empty() else 3
	var frames: int = roundi(30.0 * maxf(DevTools.argument(words, "--seconds").to_float(), 1.0))
	var seen: Dictionary[int, bool] = {}
	for frame: int in frames:
		if game.voyage.phase != VoyageSim.Phase.LEG or _failed:
			break
		if camera != null:
			var boat: Transform3D = game.world.boat_root.global_transform
			var side: float = DevTools.argument(words, "--close").to_float()
			camera.global_position = boat * Vector3(6.0 * side, 4.4, 5.5 * absf(side))
			camera.look_at(boat * Vector3(0.0, 0.9, -0.2))
			game.hud.visible = false
			game.tags.visible = false
		await _next()
		for member: CrewMember in game.voyage.leg.crew.members:
			if member.job != Station.Job.NONE and member.scoop > 20 and not seen.has(member.job):
				seen[member.job] = true
				await _shot("job_%s" % str(Station.Job.keys()[member.job]).to_lower())
	print("PLACES %s" % [game.voyage.leg.stations.spent])
	for guest: NetSession in _guests:
		guest.close()
	_guests.clear()
	GameSession.leave()
