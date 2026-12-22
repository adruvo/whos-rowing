shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Fine spray that hangs in the air for a moment (SprayField). Columns as in drops.gdshader.

#include "res://src/game/look.gdshaderinc"

uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap;

varying float part;
varying float seed;

void vertex() {
	vec3 speed = MODEL_MATRIX[0].xyz;
	vec3 born = MODEL_MATRIX[1].xyz;
	seed = MODEL_MATRIX[2].y;
	float age = flow_time - born.x;
	part = age / max(born.y, 0.01);
	vec3 at = MODEL_MATRIX[3].xyz + speed * (1.0 - exp(-2.2 * age)) / 2.2;
	at.y -= age * age * 0.35;
	float size = born.z * (0.5 + 1.1 * sqrt(max(part, 0.0))) * step(0.0, part) * step(part, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(VERTEX.xy * size, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float away = length(UV * 2.0 - 1.0);
	float cloud = texture(foam_map, UV * 0.3 + seed).g;
	float grit = texture(foam_map, UV * 1.7 + seed * 2.0).r;
	float amount = (1.0 - smoothstep(0.05, 1.0, away)) * smoothstep(0.2, 0.9, cloud + 0.35 - part * 0.3);
	ALBEDO = vec3(1.2, 1.27, 1.35);
	ALPHA = amount * (1.0 - part) * (0.24 + grit * 0.22) * smoothstep(0.0, 0.08, part);
}
