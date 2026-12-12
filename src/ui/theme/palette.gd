class_name Palette
extends RefCounted
## Colors used by code (theme builder, custom drawing). Change the look of a game here,
## then run tools/build_theme.cmd to regenerate the theme resource.

const BACKGROUND_DEEP: Color = Color("07242f")
const BACKGROUND: Color = Color("0d3a4d")
const BACKGROUND_GLOW: Color = Color("1b7f9c")
const SURFACE: Color = Color("0f4257")
const SURFACE_RAISED: Color = Color("17586f")
const SURFACE_HOVER: Color = Color("1f6e89")
const OUTLINE: Color = Color("2a7f9c")
const OUTLINE_BRIGHT: Color = Color("5fb8d1")
const TEXT: Color = Color("fff7e6")
const TEXT_DIM: Color = Color("b5d7df")
const ACCENT: Color = Color("ffc93c")
const ACCENT_BRIGHT: Color = Color("ffdc7a")
const ACCENT_TEXT: Color = Color("3a2404")
const CORAL: Color = Color("ff6b4a")
const WATER: Color = Color("48d6c9")

## Set by Settings. When on, meaning is never carried by red against green.
static var color_safe: bool = false


static func positive() -> Color:
	return Color("4cc9f0") if color_safe else Color("5fd38d")


static func negative() -> Color:
	return Color("f77f00") if color_safe else Color("ff6b6b")


static func pickup() -> Color:
	return Color("4cc9f0") if color_safe else Color("59e0c2")
