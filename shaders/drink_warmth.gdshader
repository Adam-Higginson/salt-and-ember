shader_type spatial;
// The warmth of a drink going down and spreading (#950). Laid over whoever drinks
// and over the flask, never in place of their own paint. DrinkGlow
// (scripts/player/drink_glow.gd) moves it.
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 gold : source_color = vec3(1.0, 0.58, 0.2);
uniform vec3 cream : source_color = vec3(1.0, 0.81, 0.48);
// Where it spreads from, and how far it has got, in metres.
uniform vec3 heart = vec3(0.0);
uniform float reached = 0.0;
uniform float wave = 0.0;
// A mouthful on its way down.
uniform vec3 mouthful = vec3(0.0);
uniform float mouthful_size = 0.14;
uniform float mouthful_glow = 0.0;
// Each one lights the edge of the head and shoulders too, or it is lost from behind.
uniform vec3 lips = vec3(0.0);
uniform float lips_size = 0.3;
// Hair and face take less of it from here up, in metres.
uniform float chin_height = 10000.0;
uniform float head_share : hint_range(0.0, 1.0) = 0.2;
// What has gathered round the heart, and what stays all over afterwards.
uniform float gathered = 0.0;
uniform float gathered_size = 0.13;
uniform float after = 0.0;

#include "res://shaders/drink_noise.gdshaderinc"

float round_about(vec3 at, vec3 middle, float size) {
	vec3 off = (at - middle) / max(size, 0.001);
	return exp(-dot(off, off));
}

void fragment() {
	vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 from = at - heart;
	// Long upright strokes, drifting up.
	float brush = noise(vec3(from.x * 15.0, from.y * 5.0 - TIME * 1.6, from.z * 15.0)) * 0.7
			+ noise(from * 31.0) * 0.3;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.4);
	// A soft wet edge goes through, then it lies along the outline: their own paint
	// has to stay readable all the way.
	float passed = reached - length(from) + (brush - 0.5) * 0.07;
	float front = smoothstep(0.0, 0.1, passed) * (1.0 - smoothstep(0.1, 0.34, passed));
	float filled = smoothstep(0.0, 0.1, passed) * exp(-max(passed, 0.0) * 1.2);
	float heat = wave * (front * (0.32 + 0.6 * rim) + filled * (0.06 + 1.1 * rim) * (0.6 + 0.8 * brush));
	heat += after * rim * (0.6 + brush);
	heat += mouthful_glow * round_about(at, mouthful, mouthful_size);
	heat *= mix(1.0, head_share, smoothstep(chin_height - 0.06, chin_height + 0.04, at.y));
	heat += mouthful_glow * rim * round_about(at, lips, lips_size) * 0.42;
	heat += gathered * round_about(at, heart, gathered_size) * (0.85 + 0.3 * brush);
	vec3 light = mix(gold, cream, smoothstep(0.8, 1.7, heat));
	float cover = 0.4 * (1.0 - exp(-heat * 1.4));
	ALBEDO = light * (cover + heat * 0.2);
	ALPHA = cover;
}
