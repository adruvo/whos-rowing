shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The halo of a lamp in the fog. Farther lamps are smaller and weaker, the last ones are
// only a guess.

#include "res://src/game/fog_air.gdshaderinc"

uniform vec3 lamp_color : source_color = vec3(1.0, 0.78, 0.42);
uniform float size = 2.6;

varying float power;

void vertex() {
	vec3 heart = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float away = length(heart);
	power = thick * exp(-max(away - 10.0, 0.0) / 26.0) * smoothstep(90.0, 60.0, away);
	vec3 corner = heart + vec3(VERTEX.xy * size, 0.0);
	VERTEX = fog_pin(corner, away);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float off = length(UV - 0.5) * 2.0;
	float halo = pow(max(1.0 - off, 0.0), 2.4) * 0.6 + smoothstep(0.16, 0.06, off) * 0.8;
	ALBEDO = lamp_color;
	ALPHA = halo * power;
}
