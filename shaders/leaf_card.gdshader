// The landmark trees' leafy crowns (#306, TreeCrowns): cards of painted
// leaves, cut out. Each card is lit as part of its clump (its normal points
// out from the clump's middle, in INSTANCE_CUSTOM.rgb), so a clump shades as
// one soft mass, and coloured from its clump's underside to its top
// (INSTANCE_CUSTOM.a): dark and cool under, olive through the body, gold on
// the lit tips. Light through the leaves when the sun is behind them. The
// cards sway and flutter in the shared wind.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform float cutoff : hint_range(0.0, 1.0) = 0.5;
// The on-screen targets from the art critique, as albedo.
uniform vec3 under_color : source_color = vec3(0.27, 0.29, 0.34);
uniform vec3 body_color : source_color = vec3(0.41, 0.44, 0.32);
uniform vec3 tip_color : source_color = vec3(0.64, 0.6, 0.38);
// How much each card's own facing shows against its clump's roundness.
uniform float card_normal : hint_range(0.0, 1.0) = 0.2;
uniform vec3 through_color : source_color = vec3(0.22, 0.26, 0.08);
uniform float sway = 0.06;
uniform float flutter = 0.025;

global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

// Cards thin out between the camera and the player (#635).
#include "res://shaders/foliage_fade.gdshaderinc"

varying vec3 clump_out;
varying float clump_height;
varying vec3 v_world;

void vertex() {
	clump_out = normalize(INSTANCE_CUSTOM.rgb * 2.0 - 1.0);
	clump_height = INSTANCE_CUSTOM.a;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453) * 6.283;
	// The whole card sways with the crown, its corners flutter.
	float wave = sin(TIME * 1.1 + origin.x * 0.2) * 0.65 + sin(TIME * 0.52 + origin.z * 0.3) * 0.35;
	vec2 push = wind_direction * wind_strength * (sway * (1.0 + wind_gust) + sway * 0.5 * wave);
	float flick = sin(TIME * 7.0 + phase + (VERTEX.x + VERTEX.y) * 3.0) * flutter * wind_strength;
	vec3 moved = vec3(push.x, flick, push.y);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * moved;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Lit as part of the clump, not as a flat card.
	vec3 card = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 world = normalize(mix(clump_out, card * sign(dot(card, clump_out) + 0.001), card_normal));
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(world, 0.0)).xyz);
}

void fragment() {
	if (foliage_fade_drops(v_world, FRAGCOORD.xy)) {
		discard;
	}
	vec4 leaf = texture(leaves, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec3 base = mix(under_color, body_color, smoothstep(0.0, 0.45, clump_height));
	base = mix(base, tip_color, smoothstep(0.6, 1.0, clump_height) * 0.8);
	ALBEDO = base * (0.75 + 0.35 * leaf.r);
	ROUGHNESS = 0.85;
	BACKLIGHT = through_color;
	// Both faces lit the same way (it's two-sided).
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
