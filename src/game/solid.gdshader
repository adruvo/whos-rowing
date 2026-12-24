shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Everything built by MeshKit: boats, crates, people, houses, stones. The color is in the
// vertices. COLOR.a says what it is made of: 1 matt, lower is glossier (MeshKit.glossy).
//QUALITY

#include "res://src/game/look.gdshaderinc"

uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap;
// How strong the grain of the material is.
uniform float grain = 0.22;
// Water that runs off somebody who swam.
uniform float wet = 0.0;
// People only: light on what looks at the camera, more of it on dark skin. Wet skin stays skin.
uniform float face_light = 0.0;
// Frost on somebody who is cold: blue skin, white on what looks up.
uniform float chill = 0.0;
// Snow or moss that lies on what looks up.
uniform vec4 cover : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// Metres above the origin up to which the stone is dark from the water.
uniform float tide = -100.0;

varying vec3 place;
varying vec3 up;
varying float above;
#ifdef VEIL
uniform float veil_width = 1.0;
varying vec3 stands;
#endif

void vertex() {
	place = VERTEX;
	up = MODEL_NORMAL_MATRIX * NORMAL;
	above = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - MODEL_MATRIX[3].y;
#ifdef VEIL
	stands = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
}

void fragment() {
#ifdef VEIL
	if (!IN_SHADOW_PASS && veiled(stands, FRAGCOORD.xy, veil_width)) {
		discard;
	}
#endif
	vec3 color = to_linear(COLOR.rgb);
	float gloss = 1.0 - COLOR.a;
	vec3 w = abs(normalize(cross(dFdx(place), dFdy(place))) + 1e-5);
	vec2 flat_at = w.y > max(w.x, w.z) ? place.xz : (w.x > w.z ? place.zy : place.xy);
	vec3 rough = texture(grain_map, flat_at * 0.45).rgb;
	float mottle = (rough.g - 0.5) * 0.9 + (rough.b - 0.5) * 0.7;
	color *= 1.0 + mottle * grain * (1.0 - gloss);
	vec3 n = normalize(up);
	if (!FRONT_FACING) {
		n = -n;
	}
	float lies = smoothstep(0.35, 0.7, n.y + mottle * 0.5) * cover.a;
	color = mix(color, cover.rgb * (0.85 + 0.3 * rough.r), lies);
	float soaked = max(wet, 1.0 - smoothstep(tide, tide + 0.18, above + mottle * 0.1));
	float person = step(0.001, face_light);
	color *= 1.0 - mix(0.38, 0.14, person) * soaked;
	color = mix(color, vec3(0.42, 0.62, 0.95) * (0.3 + dot(color, vec3(0.33))), chill * 0.2);
	color = mix(color, vec3(0.9, 0.95, 1.0), chill * smoothstep(0.55, 0.95, n.y + mottle * 0.6) * 0.7);
	ALBEDO = calm(color);
	ROUGHNESS = mix(mix(0.85, 0.24, gloss), mix(0.18, 0.45, person), soaked * 0.8);
	SPECULAR = mix(mix(0.25, 0.6, gloss), mix(0.7, 0.4, person), soaked);
	// The sky behind everything draws a bright line along the upper edges.
	float brim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.2);
	EMISSION = rim_tint.rgb * (color + 0.06) * brim * 0.85 * smoothstep(-0.35, 0.7, n.y);
	float bright = dot(color, vec3(0.3, 0.6, 0.1));
	float lift = face_light * mix(2.2, 0.35, smoothstep(0.04, 0.45, bright));
	EMISSION += color * lift * clamp(dot(NORMAL, VIEW), 0.0, 1.0);
}
