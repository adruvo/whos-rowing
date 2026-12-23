shader_type canvas_item;
render_mode unshaded, blend_mix, skip_vertex_transform;
// Little waves seen from above, drawn into the map of WaterMarks: which way the water leans is in
// green (x) and blue (z), one half is flat. Each one is set once and moves on its own. The
// columns of its transform: birth and life, drift (m/s), place. Colour: kind (0 a crest, 1 a ring,
// 2 the whirl an oar leaves), how long the crest is or how fast the ring runs, a seed.
// Custom data: width, strength and the way it goes (x, z).

global uniform float flow_time;
global uniform vec4 marks_place;

varying vec2 p;
varying float part;
varying float wide;
varying float ring_at;
varying flat vec4 own;
varying flat vec3 more;

void vertex() {
	float age = flow_time - MODEL_MATRIX[0].x;
	part = age / max(MODEL_MATRIX[0].y, 0.01);
	float alive = step(0.0, part) * step(part, 1.0);
	own = INSTANCE_CUSTOM;
	more = COLOR.rgb;
	vec2 at = MODEL_MATRIX[3].xy + MODEL_MATRIX[1].xy * age;
	vec2 corner = UV * 2.0 - 1.0;
	wide = own.x;
	ring_at = 0.0;
	if (more.x < 0.5) {
		// A crest gets longer and flatter on its way.
		wide *= 0.75 + 0.9 * part;
		p = corner * vec2(more.y * (0.8 + 0.9 * part), wide * 3.0);
		at += own.zw * p.y + vec2(-own.w, own.z) * p.x;
	} else if (more.x < 1.5) {
		wide *= 0.7 + 0.8 * part;
		ring_at = more.y * age;
		p = corner * (ring_at + wide * 3.0);
		at += p;
	} else {
		wide *= 0.8 + 0.7 * sqrt(max(part, 0.0));
		p = corner * wide * 2.4;
		at += p;
	}
	VERTEX = ((at - marks_place.xy) / marks_place.z + 0.5) * marks_place.w * alive;
	COLOR = vec4(1.0);
}

// How steep a little group of waves is, y in widths from its middle.
float steep(float y) {
	return (y * cos(2.1 * y) + 2.1 * sin(2.1 * y)) * exp(-0.5 * y * y) * 0.55;
}

void fragment() {
	vec2 way = vec2(0.0);
	float amount = own.y * smoothstep(0.0, 0.1, part) * pow(1.0 - clamp(part, 0.0, 1.0), 1.25);
	if (more.x < 0.5) {
		float along = UV.x * 2.0 - 1.0;
		// The crest bends a little, no wave is a ruler.
		float bend = sin(along * 3.0 + more.z * 6.3) * 0.22;
		way = own.zw * -steep(p.y / wide + bend);
		float end = 1.0 - along * along;
		amount *= end * end;
		float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
		amount *= smoothstep(0.0, 0.25, edge);
	} else if (more.x < 1.5) {
		float away = length(p);
		vec2 out_way = p / max(away, 0.001);
		way = out_way * -steep((away - ring_at) / wide);
		amount *= smoothstep(3.0, 2.2, abs(away - ring_at) / wide) * smoothstep(0.0, 0.12, away);
	} else {
		// A dimple that turns, with arms wound round it.
		float r = length(p) / wide;
		vec2 out_way = p / max(length(p), 0.001);
		float turn = atan(p.y, p.x) * sign(more.y) + r * 3.2 - part * abs(more.y) * 6.0;
		float arms = sin(turn * 2.0 + more.z * 6.3);
		way = out_way * (r * exp(-r * r * 1.6) * 1.7 + arms * 0.42 * exp(-r * r * 0.8));
		amount *= smoothstep(2.4, 1.3, r);
	}
	COLOR = vec4(0.0, clamp(way * 0.5 + 0.5, vec2(0.0), vec2(1.0)), clamp(amount, 0.0, 1.0));
}
