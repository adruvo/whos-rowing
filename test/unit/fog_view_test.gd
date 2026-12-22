extends GdUnitTestSuite
## What the player reads on the marsh: the leg counter, the banner on the fog, and that the
## shapes in the fog come from the banks only. The picture itself is compared pixel by pixel
## in tools/fog_check.gd (--autoplay=fog), which needs a window.

const MURMUR: int = 1


## Motion on, so the banner is measured while it pops up.
func before_test() -> void:
	Juice.reduced_motion = false


func test_a_voyage_never_leaves_its_last_leg() -> void:
	var voyage: VoyageSim = VoyageSim.new(MURMUR, 1, 7)
	for wanted: int in [-3, 0, 3, 4, 99]:
		voyage.leg_index = wanted
		voyage.start_leg()
		assert_int(voyage.leg_index).is_between(0, voyage.leg_total - 1)
	var state: Dictionary = voyage.to_dict()
	assert_int(VoyageState.number(state, "leg")).is_less(VoyageState.number(state, "legs"))
	var demo: VoyageSim = VoyageSim.new(0, 1, 7, RiverDefs.DEMO_LEGS)
	demo.leg_index = 3
	assert_int(demo.leg_index).is_equal(RiverDefs.DEMO_LEGS - 1)


func test_the_label_never_counts_past_the_last_leg() -> void:
	var hud: Hud = _hud()
	for case: Array in [[0, 4, "1/4"], [3, 4, "4/4"], [4, 4, "4/4"], [-1, 4, "1/4"], [9, 0, "1/1"]]:
		var leg: int = case[0]
		var legs: int = case[1]
		var shown: String = case[2]
		hud.set_title("RIVER_MURMUR", leg, legs)
		assert_str(hud.title_text()).ends_with(shown)


func test_the_banner_stands_on_a_dark_plate_in_the_middle() -> void:
	var hud: Hud = _hud()
	var middle: float = hud.get_viewport_rect().size.x * 0.5
	for text: String in ["A duck sees the way. It quacks, you row.", "Short", "Somewhat longer"]:
		hud.set_banner(text)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_float(hud.banner_rect().get_center().x).is_equal_approx(middle, 1.5)
	var panel: StyleBoxTexture = ThemeBuilder.build().get_stylebox("panel", "HudPanel")
	var board: Image = panel.texture.get_image()
	var wood: Color = board.get_pixel(board.get_width() / 2, board.get_height() / 2)
	# The plate lets some of the fog through, so it counts as it looks on the lightest fog.
	var plate: Color = FogBackdrop.MOON.lerp(Color(wood, 1.0), wood.a)
	assert_float(_contrast(Palette.TEXT, plate)).is_greater(4.5)
	assert_float(_contrast(Palette.TEXT, FogBackdrop.GLOW)).is_less(4.5)


## Trees and poles live in MultiMeshes, which hold nothing without a renderer: those are
## checked in tools/fog_check.gd.
func test_lamps_in_the_fog_stand_on_the_banks() -> void:
	for leg: int in RiverDefs.leg_count(MURMUR):
		var river: River = RiverGen.generate(MURMUR, leg, 4242)
		var fen: FenScenery = auto_free(FenScenery.new())
		fen.build(river)
		assert_int(fen.flames.size()).is_greater(10)
		for flame: Transform3D in fen.flames:
			var off: float = absf(flame.origin.x - river.center_at(-flame.origin.z))
			# The poles are crooked, a lamp may hang half a meter over the edge.
			assert_float(off).is_greater(river.half_width_at(-flame.origin.z) - 0.5)


func test_mist_tells_nothing_about_the_stumps() -> void:
	var river: River = RiverGen.generate(MURMUR, 2, 4242)
	var before: Array[Transform3D] = FogBackdrop.mist_places(river)
	assert_int(before.size()).is_greater(0)
	river.rocks.clear()
	assert_array(FogBackdrop.mist_places(river)).is_equal(before)


func _hud() -> Hud:
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	return hud


static func _contrast(one: Color, two: Color) -> float:
	var a: float = one.srgb_to_linear().get_luminance() + 0.05
	var b: float = two.srgb_to_linear().get_luminance() + 0.05
	return maxf(a, b) / minf(a, b)
