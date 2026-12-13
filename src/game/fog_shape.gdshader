shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;
// Trees and lamp poles on the banks beyond the solid fog, as silhouettes that get paler
// with the distance. At the edge they have exactly the fog color, like the real thing.

#include "res://src/game/fog_air.gdshaderinc"

uniform float spread = 46.0;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 view = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	VERTEX = fog_pin(view, length(view));
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec3 ray = place - CAMERA_POSITION_WORLD;
	float away = length(ray);
	if (away < reach || away > reach + spread) {
		discard;
	}
	vec3 way = ray / away;
	float far = (away - reach) / spread;
	vec3 wall = fog_wall(way, CAMERA_POSITION_WORLD, TIME * motion);
	vec3 shape = fog_color * mix(1.0, 0.82, smoothstep(0.0, 0.2, far));
	ALBEDO = mix(shape, wall, smoothstep(0.1, 1.0, far));
	// Feet stand in the mist.
	float feet = smoothstep(0.02, 0.10, fog_height(way, CAMERA_POSITION_WORLD));
	ALBEDO = mix(wall, ALBEDO, feet);
	ALPHA = thick;
}
