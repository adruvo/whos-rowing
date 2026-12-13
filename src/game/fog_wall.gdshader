shader_type spatial;
render_mode unshaded, cull_front, depth_draw_always, shadows_disabled, fog_disabled;
// A ball around the camera at the distance where the fog is solid. It covers everything
// farther away, hazards above all, and paints the depth of the fog instead.

#include "res://src/game/fog_air.gdshaderinc"

varying vec3 way;

void vertex() {
	way = VERTEX;
	VERTEX = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + VERTEX * reach, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	ALBEDO = fog_wall(normalize(way), CAMERA_POSITION_WORLD, TIME * motion);
	ALPHA = thick;
}
