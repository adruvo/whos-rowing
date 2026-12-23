shader_type canvas_item;
render_mode unshaded, blend_add, skip_vertex_transform;
// Where the water is full of air, seen from above, drawn into the red of the map of WaterMarks.
// The water shader turns it into lace that tears and dissolves. Columns as in marks_wave.gdshader.
// Colour: a seed. Custom data: half width, how much, the way it is long in (x, z; as long as that).

global uniform float flow_time;
global uniform vec4 marks_place;

varying float part;
varying float much;
varying flat float seed;

void vertex() {
	float age = flow_time - MODEL_MATRIX[0].x;
	part = age / max(MODEL_MATRIX[0].y, 0.01);
	float alive = step(0.0, part) * step(part, 1.0);
	much = INSTANCE_CUSTOM.y;
	seed = COLOR.r;
	// The way it was thrown runs out in the water, the current does not: that is in the columns.
	vec2 at = MODEL_MATRIX[3].xy + MODEL_MATRIX[1].xy * age;
	vec2 corner = UV * 2.0 - 1.0;
	float size = INSTANCE_CUSTOM.x * (0.6 + 0.9 * sqrt(max(part, 0.0)));
	vec2 along = INSTANCE_CUSTOM.zw;
	float stretch = max(length(along), 0.001);
	along /= stretch;
	at += (along * corner.x * stretch + vec2(-along.y, along.x) * corner.y) * size;
	VERTEX = ((at - marks_place.xy) / marks_place.z + 0.5) * marks_place.w * alive;
	COLOR = vec4(1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float turn = atan(p.y, p.x);
	float r = length(p) * (1.0 + 0.16 * sin(turn * 3.0 + seed * 20.0) + 0.1 * sin(turn * 5.0 - seed * 33.0));
	float body = 1.0 - smoothstep(0.05, 0.8, r);
	float amount = much * body * smoothstep(0.0, 0.07, part) * pow(1.0 - clamp(part, 0.0, 1.0), 1.4);
	COLOR = vec4(amount, 0.0, 0.0, 1.0);
}
