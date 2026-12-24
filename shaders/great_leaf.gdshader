// The crowns of the great trees (#902, tools/props/great_trees.py): clumps of
// painted leaf sprays round a dark heart. Every point's normal faces out of its
// clump, so a clump is lit as one soft mass. COLOR.r is how high in the clump a
// point is, COLOR.g a number of the spray's own, COLOR.b 0 for the heart.
// The light comes through the leaves from behind, and the shared wind stirs them.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform float cutoff : hint_range(0.0, 1.0) = 0.45;
uniform vec3 under_color : source_color = vec3(0.13, 0.22, 0.17);
uniform vec3 body_color : source_color = vec3(0.30, 0.42, 0.17);
uniform vec3 tip_color : source_color = vec3(0.66, 0.64, 0.26);
uniform vec3 through_color : source_color = vec3(0.34, 0.42, 0.10);
uniform float glow = 0.24;
uniform float sway = 0.10;
uniform float flutter = 0.035;

global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

// Sprays thin out between the camera and the player (#635).
#include "res://shaders/foliage_fade.gdshaderinc"

varying vec3 v_world;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(TIME * 0.9 + world.x * 0.25) * 0.65 + sin(TIME * 0.47 + world.z * 0.3) * 0.35;
	vec2 push = wind_direction * wind_strength * sway * (0.5 + wind_gust + 0.6 * wave);
	float flick = sin(TIME * 5.0 + COLOR.g * 40.0 + UV.x * 3.0) * flutter * wind_strength * COLOR.b;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(push.x, flick, push.y);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (foliage_fade_drops(v_world, FRAGCOORD.xy)) {
		discard;
	}
	float card = step(0.5, COLOR.b);
	vec4 leaf = texture(leaves, UV);
	ALPHA = mix(1.0, leaf.a, card);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	float high = clamp(COLOR.r + (COLOR.g - 0.5) * 0.3 * card, 0.0, 1.0);
	vec3 base = mix(under_color, body_color, smoothstep(0.1, 0.6, high));
	base = mix(base, tip_color, smoothstep(0.62, 1.0, high) * 0.8);
	ALBEDO = mix(mix(under_color * 0.7, body_color * 0.6, smoothstep(0.3, 0.9, high)), base * (0.45 + 0.85 * leaf.r), card);
	// Evening held among the leaves: from below a crown glows green, never black.
	EMISSION = ALBEDO * vec3(0.55, 0.75, 0.5) * glow;
	BACKLIGHT = through_color * card;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
