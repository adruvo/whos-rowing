shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Bright stylized river: scrolling bands of light, white streaks in rapids and a foam
// line along the banks. COLOR.r of the mesh says how wild the water is.

uniform vec3 deep_color : source_color = vec3(0.07, 0.55, 0.72);
uniform vec3 shallow_color : source_color = vec3(0.30, 0.83, 0.82);
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float motion = 1.0;

varying vec2 world_xz;
varying float wild;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	wild = COLOR.r;
	float wave = sin(TIME * 1.7 * motion + world_xz.y * 0.55 + world_xz.x * 0.4);
	VERTEX.y += wave * 0.05 * (1.0 + wild * 2.5) * (1.0 - COLOR.g);
}

void fragment() {
	float edge = abs(UV.x - 0.5) * 2.0;
	float speed = (0.5 + wild * 0.9) * motion;
	vec2 flow = world_xz * vec2(0.22, 0.1) + vec2(0.0, TIME * speed * 0.22);
	float n1 = noise(flow * 2.0);
	float n2 = noise(flow * 4.7 + vec2(7.3, TIME * 0.05 * motion));
	float bands = smoothstep(0.60, 0.64, n1 * 0.62 + n2 * 0.38);
	vec3 color = mix(deep_color, shallow_color, smoothstep(0.35, 1.0, edge) * 0.8);
	color = mix(color, shallow_color * 1.12, bands * 0.4);
	// The sun adds a lot on a flat surface, so keep the paint itself darker.
	color *= 0.66;
	float shore = smoothstep(0.90, 0.95, edge + (n2 - 0.5) * 0.07);
	float streak_noise = noise(world_xz * vec2(1.1, 0.16) + vec2(3.0, TIME * speed * 0.9));
	float streaks = wild * smoothstep(0.58, 0.64, streak_noise);
	float fall = COLOR.g * smoothstep(0.25, 0.6, noise(world_xz * vec2(2.0, 0.3) + vec2(0.0, TIME * 3.0 * motion)));
	color = mix(color, foam_color * 0.93, clamp(shore + streaks * 0.7 + fall + COLOR.g * 0.35, 0.0, 1.0));
	ALBEDO = color;
	ROUGHNESS = 0.55;
}
