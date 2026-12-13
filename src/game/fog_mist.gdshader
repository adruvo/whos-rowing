shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A soft sheet of mist that lies on the water and drifts. Thin: everybody has to see the
// stumps that are close.

#include "res://src/game/fog_air.gdshaderinc"

uniform float strength = 0.34;

varying float fade;
varying vec2 drift;

void vertex() {
	vec3 heart = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	heart.x += sin(TIME * motion * 0.11 + heart.z) * 1.6;
	vec3 view = (VIEW_MATRIX * vec4(heart, 1.0)).xyz + vec3(VERTEX.x * size.x, 0.0, 0.0);
	view += (VIEW_MATRIX * vec4(0.0, VERTEX.y * size.y, 0.0, 0.0)).xyz;
	float away = length(view);
	fade = thick * smoothstep(8.0, 13.0, away) * smoothstep(reach, reach - 4.0, away);
	drift = vec2(heart.z * 0.37 + TIME * motion * 0.05, heart.z);
	VERTEX = view;
	POSITION = PROJECTION_MATRIX * vec4(view, 1.0);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float soft = max(1.0 - dot(at, at), 0.0);
	float cloud = fog_cloud(vec2(UV.x * 3.0, UV.y * 1.6) + drift);
	ALBEDO = mix(fog_color, glow_color, 0.6);
	ALPHA = soft * smoothstep(0.25, 0.7, cloud) * strength * fade;
}
