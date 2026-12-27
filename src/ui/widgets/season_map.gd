class_name SeasonMap
extends Control
## The river from the harbour to the sea with the twelve stages of the season on it. Drawn by hand
## in the colors of the rivers; the stops are buttons, so mouse, keys and gamepad all work.

signal stage_picked(stage: int)

const EXTENT: Vector2 = Vector2(1430.0, 258.0)
## Land and water per river, from the gentle meadow to the dark sea.
const LAND: PackedStringArray = ["7fae55", "a9b75a", "c99a58", "6f8f6a", "c9dbe2", "56687f"]
const RIVER: Color = Color("3fa9c4")
const RIVER_EDGE: Color = Color("2b6f86")
const ROOFS: PackedStringArray = ["e4572e", "3d74b8", "b5552f", "3f7d7a", "d9a441"]
const SAND: Color = Color("e6d3a0")

var picked: int = 0

var _stones: Array[StageStone] = []
var _saved: Dictionary = {}


func _init() -> void:
	name = "SeasonMap"
	custom_minimum_size = EXTENT
	clip_contents = true


func setup(saved: Dictionary, full_game: bool, stage: int) -> void:
	_saved = saved
	picked = stage
	for index: int in StageDefs.count():
		var stone: StageStone = StageStone.create(index, saved, full_game)
		add_child(stone)
		stone.position = stop(index) - stone.middle()
		stone.pressed.connect(pick.bind(index))
		stone.focus_entered.connect(pick.bind(index))
		_stones.append(stone)
	for index: int in _stones.size():
		var left: StageStone = _stones[maxi(index - 1, 0)]
		var right: StageStone = _stones[mini(index + 1, _stones.size() - 1)]
		_stones[index].focus_neighbor_left = _stones[index].get_path_to(left)
		_stones[index].focus_neighbor_right = _stones[index].get_path_to(right)
	_show()


func stone(stage: int) -> StageStone:
	return _stones[clampi(stage, 0, _stones.size() - 1)]


func pick(stage: int) -> void:
	if stage == picked:
		return
	picked = stage
	_show()
	stage_picked.emit(stage)


func _show() -> void:
	for index: int in _stones.size():
		_stones[index].is_picked = index == picked


## Where a stage lies on the map.
static func stop(stage: int) -> Vector2:
	return course((float(stage) + 0.9) / (float(StageDefs.count()) + 0.6))


## The river on the map, t from 0 at the harbour to 1 at the sea.
static func course(t: float) -> Vector2:
	var x: float = 40.0 + t * (EXTENT.x - 90.0)
	return Vector2(x, 118.0 + 44.0 * sin(t * 17.5 + 0.6) + 13.0 * sin(t * 41.0))


func _draw() -> void:
	_land()
	var line: PackedVector2Array = PackedVector2Array()
	for step: int in 121:
		line.append(course(float(step) / 120.0 * 1.06 - 0.04))
	draw_polyline(line, SAND, 40.0, true)
	draw_polyline(line, RIVER_EDGE, 33.0, true)
	draw_polyline(line, RIVER, 27.0, true)
	var next: int = Season.next(_saved)
	var done: float = float(next if next >= 0 else StageDefs.count()) / float(StageDefs.count())
	for step: int in range(2, 118, 2):
		if float(step) / 120.0 < done:
			draw_line(line[step], line[step + 1], Color(Palette.TEXT, 0.8), 4.0, true)
	_harbour()
	_sea()


func _land() -> void:
	var parts: int = 72
	for part: int in parts:
		var t: float = float(part) / float(parts) * float(LAND.size() - 1)
		var from: Color = Color(LAND[int(t)])
		var to: Color = Color(LAND[mini(int(t) + 1, LAND.size() - 1)])
		var wide: float = EXTENT.x / float(parts)
		draw_rect(
			Rect2(float(part) * wide, 0.0, wide + 1.0, EXTENT.y),
			from.lerp(to, smoothstep(0.3, 0.7, fposmod(t, 1.0)))
		)
	var rng: SimRng = SimRng.new(12)
	for spot: int in 150:
		var at: Vector2 = Vector2(
			rng.range_float(70.0, EXTENT.x - 90.0), rng.range_float(16.0, EXTENT.y - 6.0)
		)
		var t: float = (at.x - 40.0) / (EXTENT.x - 90.0)
		if absf(at.y - course(t).y) < 62.0:
			continue
		_thing(at, int(t * float(LAND.size())), rng)


## A tree, a rock, a snowy fir or a mushroom of the last river.
func _thing(at: Vector2, river: int, rng: SimRng) -> void:
	var tall: float = rng.range_float(9.0, 17.0)
	var shade: Color = Color(Palette.BACKGROUND_DEEP, 0.22)
	draw_circle(at + Vector2(3.0, 1.0), tall * 0.42, shade)
	if river == 2 or river == 3 and rng.chance(0.5):
		var stone: Color = Color("a37a4c") if river == 2 else Color("6d7b78")
		draw_colored_polygon(
			[
				at + Vector2(-tall * 0.7, 0.0),
				at + Vector2(-tall * 0.2, -tall),
				at + Vector2(tall * 0.3, -tall * 0.7),
				at + Vector2(tall * 0.8, 0.0)
			],
			stone.darkened(rng.range_float(0.0, 0.2))
		)
		return
	var leaf: Color = Color("3f7f45") if river < 4 else Color("e8f3f5")
	if river >= 5:
		leaf = Color("33475f")
	leaf = leaf.darkened(rng.range_float(0.0, 0.22))
	draw_rect(Rect2(at + Vector2(-1.5, -4.0), Vector2(3.0, 5.0)), Color("6b4a2f"))
	if river < 2:
		draw_circle(at + Vector2(0.0, -tall * 0.7), tall * 0.5, leaf, true, -1.0, true)
		return
	for tier: int in 2:
		var low: float = -3.0 - tall * 0.45 * float(tier)
		var half: float = tall * (0.5 - 0.13 * float(tier))
		draw_colored_polygon(
			[
				at + Vector2(-half, low),
				at + Vector2(0.0, low - tall * 0.75),
				at + Vector2(half, low)
			],
			leaf
		)


## A house for everybody who was served, and pegs where the next ones will stand.
func _harbour() -> void:
	var living: PackedInt32Array = Harbour.residents(_saved)
	for stage: int in StageDefs.count():
		var foot: Vector2 = plot(stage)
		if living.has(stage):
			_house(foot, Color(ROOFS[stage % ROOFS.size()]))
			continue
		for peg: int in 3:
			var at: Vector2 = foot + Vector2(3.0 + 8.0 * float(peg), 14.0)
			draw_line(at, at + Vector2(0.0, 6.0), Color("6b4a2f"), 2.5)
		draw_line(foot + Vector2(3.0, 16.0), foot + Vector2(19.0, 16.0), Color("6b4a2f"), 1.5)


## Where the house of a client stands: three in a row, above the river and below it.
static func plot(stage: int) -> Vector2:
	var row: int = stage / 3
	var y: float = 18.0 + 34.0 * float(row) if row < 3 else course(0.0).y + 44.0
	return Vector2(8.0 + 30.0 * float(stage % 3), y + float(stage % 2) * 5.0)


func _house(foot: Vector2, roof: Color) -> void:
	draw_rect(Rect2(foot, Vector2(22.0, 20.0)), Palette.TEXT)
	draw_colored_polygon(
		[foot + Vector2(-3.0, 0.0), foot + Vector2(11.0, -14.0), foot + Vector2(25.0, 0.0)], roof
	)
	draw_rect(Rect2(foot + Vector2(8.0, 8.0), Vector2(6.0, 12.0)), Color("6b4a2f"))


func _sea() -> void:
	var edge: float = EXTENT.x - 62.0
	var water: PackedVector2Array = [Vector2(EXTENT.x, 0.0)]
	for step: int in 13:
		var y: float = EXTENT.y * float(step) / 12.0
		water.append(Vector2(edge + 12.0 * sin(float(step) * 1.4), y))
	water.append(EXTENT)
	draw_colored_polygon(water, RIVER_EDGE)
	for wave: int in 7:
		var at: Vector2 = Vector2(edge + 30.0 + float(wave % 2) * 10.0, 20.0 + float(wave) * 35.0)
		draw_arc(at, 8.0, PI * 0.1, PI * 0.9, 8, Color(Palette.TEXT, 0.5), 2.5, true)
