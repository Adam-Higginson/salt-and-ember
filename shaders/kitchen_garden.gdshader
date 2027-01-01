// What grows in Tess's kitchen garden, and the rags tied to her frames (#1154).
//
// tools/props/tess_garden.py lays each leaf from one painted picture and keeps a tint in the
// vertex colours (half as bright as it is meant, so that a leaf can be lit up), how matt it is in
// their alpha, and in the second UV how far a corner blows about, in metres, and to what beat.
// A stalk is tied to its cane, so a row trembles at its leaf tips and never leans as a whole.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cutoff : hint_range(0.0, 1.0) = 0.42;
uniform vec4 tint : source_color = vec4(1.0);
// How much of the sun comes through from behind, and in what colour.
uniform vec3 through : source_color = vec3(0.50, 0.58, 0.10);
uniform float glow_through = 0.55;
// Cloth streams downwind and ripples along its length. Leaves only nod.
uniform float cloth : hint_range(0.0, 1.0) = 0.0;
uniform vec2 seaward = vec2(0.0, 0.0);
uniform float sway = 1.0;
// A little light of its own, for flowers that must be found at dusk.
uniform float lift : hint_range(0.0, 1.0) = 0.0;

global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

#include "res://shaders/foliage_fade.gdshaderinc"

varying vec3 v_world;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = UV2.x * sway * wind_strength;
	float beat = (1.0 - UV2.y) * TAU + at.x * 0.9 + at.z * 0.6;
	float slow = sin(TIME * 1.25 + beat) * 0.6 + sin(TIME * 2.3 + beat * 1.7) * 0.4;
	float quick = sin(TIME * 5.2 + beat * 3.0);
	vec3 nod = vec3(wind_direction.x, 0.0, wind_direction.y) * (0.35 + 0.8 * slow + 0.9 * wind_gust)
			+ vec3(0.0, 0.28 * quick + 0.35 * slow, 0.0);
	float run = TIME * 4.6 + beat - UV2.x * 26.0;
	// Off the sea wall the air curls back out over the water, and the rags go with it.
	vec2 off = normalize(wind_direction * 0.35 + seaward);
	vec3 stream = vec3(off.x, 0.0, off.y)
			* (0.95 + 0.9 * wind_gust + 0.22 * sin(TIME * 1.1 + beat))
			+ vec3(-off.y, 0.0, off.x) * 0.42 * sin(run)
			+ vec3(0.0, -0.08 + 0.30 * wind_gust + 0.36 * sin(run * 0.83 + 1.0), 0.0);
	at += mix(nod, stream, cloth) * loose;
	v_world = at;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (foliage_fade_drops(v_world, FRAGCOORD.xy)) {
		discard;
	}
	// A rag close to the follow camera is a red slab across the picture, so it thins out sooner.
	if (cloth > 0.5 && fade_tube > 0.0) {
		float near_rag = 1.0 - smoothstep(1.75, 2.1, distance(v_world, fade_camera));
		if (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) < near_rag) {
			discard;
		}
	}
	vec4 leaf = texture(leaves, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec3 base = leaf.rgb * COLOR.rgb * 2.0 * tint.rgb;
	ALBEDO = base;
	// Only something glossy (a tomato, a pod) is darker than matt in the alpha.
	ROUGHNESS = mix(0.46, 0.86, smoothstep(0.35, 1.0, COLOR.a));
	SPECULAR = 0.28;
	// Lit from its upper side whichever way it is seen, so a turned leaf doesn't go black.
	NORMAL = FRONT_FACING ? NORMAL : normalize(NORMAL * vec3(0.8, 1.0, 0.8));
	BACKLIGHT = through * glow_through * smoothstep(0.85, 1.0, COLOR.a);
	EMISSION = base * lift;
}
