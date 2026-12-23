shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, alpha_to_coverage;
// Trees, bushes, grass and reeds: cards with leaves from an atlas around a dark core. The
// normals point out of the crown, so many cards are lit like one round, soft shape.
// UV2.x: 0 bark, 0.5 the core, 1 a card. UV2.y: how far it swings in the wind, for bark how
// pale it is. COLOR is the shade times the color of the instance.
//QUALITY

#include "res://src/game/look.gdshaderinc"

uniform sampler2D leaf_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap;
uniform vec3 bark : source_color = vec3(0.33, 0.22, 0.15);
uniform float snow = 0.0;
uniform float wind = 1.0;

// Compatibility only: the core against its paint, the darkest a leaf gets, and how much of its
// own color it gives back in the shade.
const float CORE_LIFT = 4.5;
const float LEAF_FLOOR = 0.7;
const float SHADE_LIFT = 0.85;

varying vec3 out_way;
varying vec3 place;
varying vec3 stands;
varying float close;

void vertex() {
	out_way = NORMAL;
	place = VERTEX;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = UV2.x > 0.25 ? UV2.y : 0.0;
	float gust = 0.6 + 0.4 * sin(flow_time * 0.37 + root.x * 0.05 + root.z * 0.03);
	float push = sin(flow_time * 1.1 + root.x * 0.7 + root.z * 0.4) * 0.6
			+ sin(flow_time * 2.9 + here.x * 1.7 + here.z * 1.3 + here.y) * 0.4;
	VERTEX.xz += vec2(0.9, 0.5) * push * gust * sway * wind * 0.12;
	VERTEX.y += sin(flow_time * 3.7 + here.x * 2.1 + here.y * 1.9) * sway * wind * 0.02;
	stands = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	close = may_be_veiled(stands) ? 1.0 : 0.0;
}

void fragment() {
	if (close > 0.0 && !IN_SHADOW_PASS && veiled(stands, FRAGCOORD.xy, 1.0)) {
		discard;
	}
	vec3 n = normalize(out_way);
	vec3 tint = to_linear(COLOR.rgb);
	vec3 color;
	// Bark and core are solid. It has to be said: with alpha to coverage a part of the mesh that
	// sets no alpha comes out half transparent.
	ALPHA = 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.0;
	ALPHA_ANTIALIASING_EDGE = 0.0;
	ALPHA_TEXTURE_COORDINATE = UV;
	if (UV2.x < 0.25) {
		float rough = texture(grain_map, vec2(UV.x * 0.6, UV.y * 0.12).yx).b;
		color = mix(bark, vec3(0.78, 0.76, 0.70), UV2.y);
		float ring = step(0.8, texture(grain_map, vec2(UV.x * 0.2, UV.y * 0.55)).g);
		color *= 0.45 + 1.1 * rough;
		color *= 1.0 - ring * UV2.y * 0.6;
	} else if (UV2.x < 0.75) {
		color = tint;
	} else {
		vec4 leaf = texture(leaf_map, UV);
		// Far away the mipmaps eat the leaves: the edge moves with the distance.
		ALPHA = leaf.a;
		ALPHA_SCISSOR_THRESHOLD = mix(0.45, 0.22, smoothstep(12.0, 60.0, -VERTEX.z));
		// On top of the threshold, not instead of it.
		ALPHA_ANTIALIASING_EDGE = 0.12;
		ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(leaf_map, 0));
		color = tint * leaf.r * leaf.r * 3.3;
	}
	vec3 leafy = color;
	float white = 0.0;
	if (snow > 0.0) {
		float load = texture(grain_map, place.xz * 0.35 + place.y * 0.1).g - 0.5;
		float lies = smoothstep(0.28, 0.62, n.y + load * 0.9 + (UV2.x > 0.75 ? 0.10 : -0.1));
		white = lies * snow;
		color = mix(color, vec3(0.80, 0.87, 0.97), white);
	}
	ALBEDO = calm(color);
	NORMAL = normalize((VIEW_MATRIX * vec4((MODEL_NORMAL_MATRIX * n), 0.0)).xyz);
	ROUGHNESS = 1.0;
	BACKLIGHT = UV2.x > 0.25 ? color * 0.35 : vec3(0.0);
	float brim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_tint.rgb * color * brim * 0.35 * smoothstep(-0.3, 0.6, n.y);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// No backlight and no soft toe of the tone curve here: the side in the shade and the core
	// went black and the greens burned. The darkest paint is lifted, some light comes from the
	// leaf itself, and there is a little less color in it.
	if (UV2.x > 0.25) {
		vec3 lit = UV2.x < 0.75 ? tint * CORE_LIFT : max(leafy, tint * LEAF_FLOOR);
		color = mix(lit, vec3(0.80, 0.87, 0.97), white);
	}
	if (UV2.x > 0.25) {
		color = mix(color, vec3(dot(color, vec3(0.3, 0.59, 0.11))), 0.22);
		ALBEDO = calm(color);
		// Snow has light enough of its own: only what is under it is lifted.
		EMISSION += color * SHADE_LIFT * (1.0 - 0.75 * white) + vec3(0.004, 0.010, 0.010);
	}
#endif
}
