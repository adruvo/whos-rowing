class_name ThemeIcons
extends RefCounted
## Small antialiased icons drawn in code for the theme (slider knob, toggle switch), so
## the template ships without image assets.

const SWITCH_SIZE: Vector2i = Vector2i(84, 44)


## Filled circle with a ring.
static func knob(size: int, fill: Color, ring: Color) -> ImageTexture:
	var image: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var center: Vector2 = Vector2(size, size) * 0.5
	var radius: float = float(size) * 0.5 - 1.0
	for y: int in size:
		for x: int in size:
			var distance: float = (Vector2(x + 0.5, y + 0.5) - center).length()
			var color: Color = ring.lerp(fill, _cover(radius - 4.0 - distance))
			color.a *= _cover(radius - distance)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


## Pill shaped toggle with the knob on the right when on.
static func switch(on: bool, track: Color, knob_color: Color) -> ImageTexture:
	var width: int = SWITCH_SIZE.x
	var height: int = SWITCH_SIZE.y
	var image: Image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var half: float = float(height) * 0.5
	var left: Vector2 = Vector2(half, half)
	var right: Vector2 = Vector2(float(width) - half, half)
	var knob_center: Vector2 = right if on else left
	for y: int in height:
		for x: int in width:
			var point: Vector2 = Vector2(x + 0.5, y + 0.5)
			var nearest: Vector2 = Vector2(clampf(point.x, left.x, right.x), half)
			var color: Color = track
			var knob_cover: float = _cover(half - 7.0 - (point - knob_center).length())
			color = color.lerp(knob_color, knob_cover)
			color.a *= _cover(half - 1.0 - (point - nearest).length())
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


static func _cover(signed_distance: float) -> float:
	return clampf(signed_distance + 0.5, 0.0, 1.0)
