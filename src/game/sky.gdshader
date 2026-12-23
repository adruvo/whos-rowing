shader_type sky;
// The sky of a river: a gradient, the sun, painted clouds and three ridges of hills that fade
// into the haze. Below the horizon it has the color of the land, which lights things from
// below.

uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 land : source_color;
uniform vec3 ridge : source_color;
uniform vec3 sun_color : source_color;
uniform vec3 sun_way = vec3(0.3, 0.4, -0.8);
uniform float clouds = 0.5;
uniform float peaks = 0.5;
uniform float stars = 0.0;
uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap;

float hills(float turn, float scale, float seed) {
	float broad = texture(foam_map, vec2(turn * scale, seed)).g;
	float sharp = texture(foam_map, vec2(turn * scale * 2.7, seed + 0.31)).g;
	return mix(broad, 1.0 - abs(broad * 2.0 - 1.0), peaks * 0.7) * 0.75 + sharp * 0.25;
}

void sky() {
	float up = EYEDIR.y;
	vec3 color = mix(horizon, top, pow(clamp(up, 0.0, 1.0), 0.55));
	float sun = max(dot(EYEDIR, normalize(sun_way)), 0.0);
	color += sun_color * (pow(sun, 8.0) * 0.22 + pow(sun, 90.0) * 0.5);
	color += sun_color * smoothstep(0.9988, 0.9993, sun) * 3.0;
	if (up > 0.0 && !AT_CUBEMAP_PASS) {
		vec2 at = EYEDIR.xz / (up + 0.16);
		float cloud = texture(foam_map, at * 0.055).g * 0.65 + texture(foam_map, at * 0.13 + 0.2).g * 0.35;
		float body = smoothstep(0.72 - clouds * 0.35, 0.95 - clouds * 0.3, cloud) * smoothstep(0.0, 0.16, up);
		float lit = texture(foam_map, at * 0.055 + sun_way.xz * 0.012).g;
		vec3 puff = mix(vec3(1.0), horizon * 0.86, smoothstep(0.45, 0.85, lit)) * mix(vec3(1.0), sun_color, 0.35);
		color = mix(color, puff, body * 0.8);
		// One star in a cell now and then, round, never two of the same size.
		vec2 grid = EYEDIR.xy / max(abs(EYEDIR.z), 0.2) * 70.0;
		vec2 cell = floor(grid);
		float dice = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5);
		float big = fract(dice * 1571.3);
		vec2 place = vec2(0.3) + 0.4 * vec2(fract(dice * 913.7), fract(dice * 2741.1));
		float dot_of_light = 1.0 - smoothstep(0.02, mix(0.09, 0.2, big * big), distance(fract(grid), place));
		color += step(0.985, dice) * dot_of_light * stars * smoothstep(0.0, 0.3, up) * (1.0 - body);
	}
	float turn = atan(EYEDIR.x, -EYEDIR.z) * 0.15915;
	for (int layer = 2; layer >= 0; layer--) {
		float far = float(layer) / 2.0;
		float line = hills(turn, 1.0 + far * 1.0, 0.13 + far * 0.4) * mix(0.10, 0.34, peaks) * mix(0.62, 1.0, far) - 0.02;
		float inside = smoothstep(line + 0.002, line - 0.002, up);
		vec3 tone = mix(ridge, horizon, 0.38 + far * 0.38);
		// Light on the crest, haze at the foot.
		tone = mix(tone, horizon, smoothstep(line, -0.02, up) * 0.55);
		color = mix(color, tone, inside);
	}
	color = mix(color, land, smoothstep(0.0, -0.12, up));
	COLOR = color;
}
