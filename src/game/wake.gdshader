shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// The wake: strips of foam behind the boat that spread and dissolve. UV.x across the strip,
// UV.y metres of the way that was rowed, COLOR.a how fresh it is.

#include "res://src/game/look.gdshaderinc"

uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rough = 0.0;

void vertex() {
	VERTEX.y += wave(VERTEX.xz, rough, flow_time);
	vec3 eye_at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(eye_at + normalize(-eye_at) * 0.14, 1.0);
}

void fragment() {
	float side = abs(UV.x * 2.0 - 1.0);
	float lace = texture(foam_map, vec2(UV.x * 0.34 + UV2.x, UV.y * 0.17)).r * 0.65
			+ texture(foam_map, vec2(UV.x * 0.7 + UV2.x, UV.y * 0.42)).r * 0.5;
	float fresh = COLOR.a;
	float mask = 1.0 - smoothstep(0.35, 1.0, side);
	float gone = mix(0.62, 0.10, fresh);
	float amount = mask * smoothstep(gone, gone + 0.22, lace + mask * 0.22 * fresh);
	ALBEDO = calm(vec3(1.3, 1.36, 1.42));
	ALPHA = clamp(amount, 0.0, 1.0) * smoothstep(0.0, 0.25, fresh) * 0.9;
}
