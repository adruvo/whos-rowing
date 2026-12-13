// The picture inside a fog bank: what lies behind the last thing that can still be seen.
// Shared by the wall itself and by the shapes that stand in it, so both agree on a color.

uniform vec3 fog_color : source_color = vec3(0.55, 0.52, 0.70);
uniform vec3 glow_color : source_color = vec3(0.82, 0.77, 0.86);
uniform vec3 high_color : source_color = vec3(0.45, 0.48, 0.70);
uniform vec3 moon_color : source_color = vec3(1.0, 0.92, 0.80);
uniform vec3 moon_way = vec3(-0.17, -0.10, -0.98);
// Where the fog of the engine is solid, in meters from the camera.
uniform float reach = 22.5;
uniform float thick = 0.0;
uniform float water_level = 0.0;
uniform float motion = 1.0;

float fog_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float fog_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(fog_hash(i), fog_hash(i + vec2(1.0, 0.0)), f.x),
			mix(fog_hash(i + vec2(0.0, 1.0)), fog_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fog_cloud(vec2 p) {
	return fog_noise(p) * 0.6 + fog_noise(p * 2.1 + 17.0) * 0.28 + fog_noise(p * 4.3 + 5.0) * 0.12;
}

// Height over the line where the water disappears. 0 there, so the wall meets the water
// in exactly the fog color and gives nothing away.
float fog_height(vec3 way, vec3 eye) {
	return way.y - (water_level - eye.y) / reach;
}

vec3 fog_wall(vec3 way, vec3 eye, float time) {
	float up = fog_height(way, eye);
	float turn = atan(way.x, -way.z);
	vec3 color = mix(fog_color, glow_color, smoothstep(0.07, 0.27, up) * 0.75);
	color = mix(color, high_color, smoothstep(0.24, 0.62, up) * 0.85);
	float moon = max(dot(way, normalize(moon_way)), 0.0);
	float above = smoothstep(0.06, 0.16, up);
	color = mix(color, moon_color, above * (pow(moon, 22.0) * 0.5 + pow(moon, 160.0) * 0.3));
	color = mix(color, moon_color * 1.08, above * smoothstep(0.9982, 0.9990, moon) * 0.6);
	// Long banks, the far ones slower than the near ones.
	float far = fog_cloud(vec2(turn * 5.0 + time * 0.018, up * 17.0 + eye.x * 0.01));
	float near = fog_cloud(vec2(turn * 3.2 - time * 0.04 + eye.x * 0.03, up * 10.0 + 40.0));
	color = mix(color, glow_color * 1.05, above * smoothstep(0.50, 0.72, far) * 0.42);
	color = mix(color, fog_color, smoothstep(0.46, 0.70, near) * 0.62 * smoothstep(0.42, 0.10, up));
	return color;
}

// Moves a point beyond the wall to just in front of it, keeping its place on the screen
// and the order by distance.
vec3 fog_pin(vec3 view, float away) {
	float deep = clamp((away - reach) / 70.0, 0.0, 1.0);
	return away < reach ? view : normalize(view) * reach * mix(0.95, 0.99, deep);
}
