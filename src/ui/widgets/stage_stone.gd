class_name StageStone
extends Button
## A stop on the map of the season (SeasonMap): a round sign with its number, bigger with a picture
## for a big one, a lock while it is not open, and its three seals underneath.

const EXTENT: Vector2 = Vector2(96.0, 116.0)
const FAR: float = 27.0
const FAR_BIG: float = 38.0

var stage: int = 0
var seals: int = 0
var is_open: bool = true
## The one the card is about.
var is_picked: bool = false:
	set(value):
		is_picked = value
		queue_redraw()


static func create(new_stage: int, saved: Dictionary, full_game: bool) -> StageStone:
	var made: StageStone = StageStone.new()
	made.name = "Stage%d" % (new_stage + 1)
	made.stage = new_stage
	made.seals = Season.seals(saved, new_stage)
	made.is_open = Season.is_open(saved, new_stage, full_game)
	made.custom_minimum_size = EXTENT
	made.size = EXTENT
	made.flat = true
	made.tooltip_text = StageDefs.name_key(new_stage)
	for style: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		made.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	for change: Signal in [made.focus_entered, made.focus_exited, made.mouse_entered]:
		change.connect(made.queue_redraw)
	made.mouse_exited.connect(made.queue_redraw)
	return made


func _draw() -> void:
	var is_big: bool = StageDefs.is_big(stage)
	var far: float = FAR_BIG if is_big else FAR
	var at: Vector2 = middle()
	var face: Color = Palette.ACCENT if is_open else Color("5f7f88")
	if is_open and seals & StageDefs.ARRIVED:
		face = Color("f4e6c4")
	if is_picked or has_focus() or is_hovered():
		draw_circle(
			at, far + 9.0, Color(Palette.TEXT, 0.95 if is_picked else 0.5), true, -1.0, true
		)
	draw_circle(at + Vector2(0.0, 4.0), far + 3.0, Color(Palette.BACKGROUND_DEEP, 0.55))
	draw_circle(at, far + 3.0, Palette.ACCENT_TEXT, true, -1.0, true)
	draw_circle(at, far, face, true, -1.0, true)
	var ink: Color = Palette.ACCENT_TEXT if is_open else Color("2b4650")
	if is_big:
		_sign(at, far * 0.62, ink)
	elif not is_open:
		_lock(at, ink)
	else:
		var font: Font = get_theme_font(&"font", &"HeaderLabel")
		var text: String = str(stage + 1)
		var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30).x
		draw_string(
			font, at + Vector2(-wide * 0.5, 11.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, ink
		)
	if not is_open:
		if is_big:
			_lock(at + Vector2(far * 0.75, far * 0.7), Palette.TEXT_DIM)
		return
	for index: int in StageDefs.SEALS:
		var under: Vector2 = at + Vector2(float(index - 1) * 22.0, far + 15.0)
		WaxSeal.paint(self, under, 9.0, 1 << index, seals & (1 << index) != 0)


func middle() -> Vector2:
	return Vector2(EXTENT.x * 0.5, 50.0)


func _lock(at: Vector2, ink: Color) -> void:
	draw_arc(at + Vector2(0.0, -4.0), 7.0, PI, TAU, 12, ink, 4.0, true)
	draw_rect(Rect2(at + Vector2(-10.0, -4.0), Vector2(20.0, 15.0)), ink)


## A cake, a flag, a bell and an arm with suckers.
func _sign(at: Vector2, far: float, ink: Color) -> void:
	match StageDefs.rule(stage):
		StageDefs.Rule.WEDDING:
			for tier: int in 3:
				var half: float = far * (0.95 - 0.28 * float(tier))
				var top: float = far * (0.35 - 0.45 * float(tier))
				draw_rect(Rect2(at + Vector2(-half, top), Vector2(half * 2.0, far * 0.36)), ink)
			draw_circle(at + Vector2(0.0, -far * 0.78), far * 0.17, Palette.CORAL)
		StageDefs.Rule.REGATTA:
			draw_line(at + Vector2(-far * 0.5, -far), at + Vector2(-far * 0.5, far), ink, 4.0, true)
			for part: int in 8:
				var step: Vector2 = Vector2(
					float(part % 4) * 0.34 - 0.42, -1.0 + 0.4 * float(part / 4)
				)
				if (part + part / 4) % 2 == 0:
					draw_rect(Rect2(at + step * far, Vector2(far * 0.34, far * 0.4)), ink)
			draw_arc(at + Vector2(far * 0.25, far * 0.45), far * 0.5, 0.0, PI, 12, ink, 5.0, true)
		StageDefs.Rule.BELL:
			var body: PackedVector2Array = PackedVector2Array()
			for step: int in 9:
				var turn: float = PI + PI * float(step) / 8.0
				body.append(at + Vector2(cos(turn) * 0.55, sin(turn) * 0.75 - 0.1) * far)
			body.append(at + Vector2(0.9, 0.55) * far)
			body.append(at + Vector2(-0.9, 0.55) * far)
			draw_colored_polygon(body, ink)
			draw_circle(at + Vector2(0.0, far * 0.72), far * 0.2, ink)
		_:
			var arm: PackedVector2Array = PackedVector2Array()
			for step: int in 14:
				var part: float = float(step) / 13.0
				var turn: float = part * 4.6 - 1.2
				arm.append(at + Vector2(cos(turn), sin(turn)) * far * (1.0 - part * 0.75))
			draw_polyline(arm, ink, 9.0, true)
			for step: int in range(1, 11, 3):
				draw_circle(arm[step], 2.6, Palette.ACCENT_BRIGHT)
