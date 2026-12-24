// The gold leaf in the letters of her name (tools/ship/make_name_board.py): tarnished
// and flaking on the ghost, in places down to bare dark wood, and whole again once the great
// lantern's light has reached it. Lightning finds what gold is left.
shader_type spatial;
#include "res://shaders/ship/relight.gdshaderinc"

uniform sampler2D paint : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 gold_dark : source_color = vec3(0.5, 0.27, 0.09);
uniform vec3 gold : source_color = vec3(0.86, 0.58, 0.2);
uniform vec3 gold_light : source_color = vec3(1.0, 0.84, 0.48);
// What the gold was laid on, and is showing again.
uniform vec3 bare : source_color = vec3(0.17, 0.145, 0.14);
// How dull the gold has gone.
uniform float tarnish : hint_range(0.0, 1.0) = 0.45;
// How much of it is left on the ghost.
uniform float kept_gold : hint_range(0.0, 1.0) = 0.7;
// How hard lightning lights what's left, and the bare wood beside it.
uniform float flare = 1.5;
// How bright a flash of lightning is now, 0 to 1 (NameBoard).
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 facing;

void vertex() {
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lit = reach > 0.0 ? 1.0 : 0.0;
	float edge = 0.0;
	if (reach > 0.0 && reach < WHOLE) {
		float out_by = beyond(spot);
		lit = 1.0 - smoothstep(-0.5, 0.1, out_by);
		edge = exp(-abs(out_by) * mix(2.6, 1.5, lit)) * mix(0.3, 3.2, lit);
	}
	float shut = COLOR.a;
	float tone = texture(paint, UV).r;
	vec3 fresh = tone < 0.5 ? mix(gold_dark, gold, tone * 2.0) : mix(gold, gold_light, tone * 2.0 - 1.0);

	// It goes in patches first, then in chips round their edges.
	float left = cloud(spot * 9.0) * 0.34 + cloud(spot * 34.0) * 0.36 + cloud(spot * 110.0) * 0.3;
	float leaf = smoothstep(-0.02, 0.02, left - mix(0.7, 0.3, kept_gold));
	float grey = dot(fresh, vec3(0.3, 0.59, 0.11));
	vec3 dull = mix(fresh, vec3(grey) * vec3(0.8, 0.76, 0.62), tarnish) * 0.8;
	vec3 old = mix(bare * (0.7 + 0.6 * tone), dull, leaf);

	float whole = mix(leaf, 1.0, lit);
	ALBEDO = mix(old, fresh, lit) * mix(0.6, 1.0, shut);
	NORMAL_MAP = texture(relief, UV).rgb;
	METALLIC = 0.45 * whole;
	ROUGHNESS = mix(0.9, mix(0.55, 0.36, lit), whole);
	SPECULAR = 0.35;
	AO = mix(0.5, 1.0, shut);
	EMISSION = ember.rgb * edge * (0.35 + ALBEDO);
	// The lightning is high and off the bow, so the cuts keep a bright and a dark wall.
	float caught = 0.3 + 1.1 * pow(max(dot(normalize(facing), normalize(vec3(-0.75, 0.6, -0.35))), 0.0), 2.0);
	EMISSION += fresh * vec3(0.9, 1.0, 1.2) * flash * flare * caught * (0.55 + 0.7 * tone) * mix(0.1, 1.0, whole);
}
