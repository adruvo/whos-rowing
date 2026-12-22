shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A beam of light between the walls of a gorge, with dust that drifts in it. UV.x runs
// across the beam, UV.y from the rim down to the water, UV2.x is a dice for each beam.

#include "res://src/game/look.gdshaderinc"

global uniform vec4 glint_tint : source_color;

uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap;
uniform float strength = 0.2;
uniform float motion = 1.0;

void fragment() {
	float t = flow_time * motion;
	float across = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float along = smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.72, UV.y);
	float dust = texture(foam_map, vec2(UV.x * 0.22 + UV2.x + t * 0.006, UV.y * 0.5 - t * 0.01)).g;
	float ribs = texture(foam_map, vec2(UV.x * 0.4 + UV2.x * 3.0 + t * 0.004, 0.3)).g;
	float breath = 0.8 + 0.2 * sin(t * 0.4 + UV2.x * 20.0);
	// Never a white wall before the lens.
	float near = smoothstep(6.0, 16.0, -VERTEX.z) * smoothstep(95.0, 55.0, -VERTEX.z);
	ALBEDO = glint_tint.rgb * strength * (0.35 + 0.9 * ribs) * (0.5 + 0.7 * dust) * breath;
	ALPHA = across * along * near;
}
