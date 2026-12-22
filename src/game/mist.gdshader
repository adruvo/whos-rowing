shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Soft clouds of spray that face the camera. COLOR.a fades one of them; near a surface it
// thins out, so it never shows a hard cut.
//QUALITY

#include "res://src/game/look.gdshaderinc"

uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.93, 0.97, 1.0, 0.5);
#ifndef LOW
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
#endif

varying float own;

void vertex() {
	own = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.21) + INSTANCE_CUSTOM.x;
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	facing[0] *= length(MODEL_MATRIX[0].xyz);
	facing[1] *= length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float round_edge = 1.0 - smoothstep(0.1, 1.0, length(p));
	float cloud = texture(foam_map, UV * 0.33 + own + vec2(0.0, flow_time * 0.05)).g;
	float amount = round_edge * smoothstep(0.15, 0.85, cloud + round_edge * 0.35);
#ifndef LOW
	float behind = eye_distance(texture(depth_map, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX);
	amount *= smoothstep(0.0, 1.1, behind + VERTEX.z);
#endif
	amount *= smoothstep(1.5, 5.0, -VERTEX.z);
	ALBEDO = tint.rgb;
	ALPHA = amount * COLOR.a * tint.a;
}
