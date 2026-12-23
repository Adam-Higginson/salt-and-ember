// Every painted surface of the Salt and Ember, as the ghost and as the ship she
// was. Both are here, so the light from the great lantern can turn one into the
// other on the same timber (ship_state.gd says how far it has got).
#include "res://shaders/ship/relight.gdshaderinc"

// Made together by tools/ship/paint_sheets.py: see there for the channels.
uniform sampler2D paint : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

group_uniforms kept_ship;
uniform vec3 kept_dark : source_color = vec3(0.33, 0.14, 0.09);
uniform vec3 kept_body : source_color = vec3(0.59, 0.29, 0.15);
uniform vec3 kept_light : source_color = vec3(0.8, 0.45, 0.24);
uniform float kept_rough : hint_range(0.0, 1.0) = 0.78;
uniform float kept_relief : hint_range(0.0, 3.0) = 1.0;
group_uniforms ghost_ship;
uniform vec3 ghost_dark : source_color = vec3(0.23, 0.19, 0.2);
uniform vec3 ghost_body : source_color = vec3(0.46, 0.41, 0.38);
uniform vec3 ghost_light : source_color = vec3(0.67, 0.64, 0.58);
uniform float ghost_rough : hint_range(0.0, 1.0) = 0.92;
uniform float ghost_relief : hint_range(0.0, 3.0) = 1.5;
// How much of her old paint clings on where the weather can't reach.
uniform float old_paint : hint_range(0.0, 1.0) = 0.3;
// A bloom over the ghost, in patches: salt on timber, verdigris on gilt.
uniform vec3 bloom : source_color = vec3(0.75, 0.78, 0.75);
uniform float bloomed : hint_range(0.0, 1.0) = 0.15;
// How much of that is broad patches; the rest gathers in seams and corners.
uniform float patchy : hint_range(0.0, 1.0) = 1.0;
group_uniforms;
uniform float worn_edges : hint_range(0.0, 1.0) = 0.6;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
// 1 where the sea reaches: weed and wet about the waterline.
uniform float waterline : hint_range(0.0, 1.0) = 0.0;
// How brightly it glows of itself once she's lit (window panes).
uniform float lit_within = 0.0;
uniform float see_through : hint_range(0.0, 1.0) = 0.0;

varying float up;
// How far a fold of sailcloth turns to the light, or below nought from it.
varying float folded;

vec3 ramp(vec3 dark, vec3 body, vec3 light, float t) {
	return t < 0.5 ? mix(dark, body, t * 2.0) : mix(body, light, t * 2.0 - 1.0);
}

// How far the wind pushes a sail aft (or, below nought, fills it forward) at p.
// swing.z is the wind: with none she hangs slack and barely stirs; with it she fills,
// and gusts roll across the cloth with ripples running after them.
float canvas(vec3 p, float much) {
	float turn = TAU * swing.x;
	float blow = swing.z;
	float slack = 1.8 * much * (1.0 - much) * (1.0 - blow);
	float breath = (sin(turn * 0.8 - p.y * 0.35) * 0.26 + sin(turn * 2.1 + p.x * 0.5) * 0.09) * (0.3 + blow);
	float along = turn * 2.3 - p.x * 0.75 + p.y * 0.45;
	float gust = smoothstep(-0.1, 1.0, sin(along)) * (0.75 + 0.25 * sin(turn * 0.37)) * blow;
	float ripples = sin(along * 5.0 + sin(p.y * 1.3) * 0.8) * gust * 0.1;
	float shiver = sin(turn * 7.0 + p.x * 1.7 + p.y * 1.1) * 0.07 * much * (0.35 + 0.65 * blow);
	return (slack - breath - 0.75 * gust - ripples - shiver) * much;
}

// Moves what hangs, billows or trails. The builder's second UVs say how (hangs()
// in make_salt_and_ember.py): a kind plus how late it swings, and how much. The
// roll is the same one Swinging makes, so a lamp and its chain keep together.
vec3 swayed(vec3 p, float kind, float much) {
	float late = fract(kind);
	float turn = TAU * (swing.x + late * 0.4);
	// Small things on short hooks, which swing late, swing wider than a lamp's chain.
	float wide = kind < 1.0 && late > 0.001 ? 2.8 : 1.0;
	vec2 angle = swing.y * wide * vec2(sin(turn), 0.35 * sin(turn * 0.71 + 1.3));
	if (kind < 1.0) {  // stiff, from a hook
		return p + vec3(sin(angle.x) * much, much * (1.0 - cos(angle.x)), -sin(angle.y) * much);
	}
	if (kind < 2.0) {  // sailcloth: it fills and slackens, and shivers at its foot
		return p + vec3(sin(angle.x) * much * 0.6, 0.0, canvas(p, much));
	}
	if (kind < 3.0) {  // a taut line
		float thrum = sin(TAU * swing.x * 5.3 + late * 40.0) * 0.012;
		return p + vec3((angle.x * 0.9 + thrum) * much, -abs(angle.x) * much * 0.5, angle.y * much * 0.6);
	}
	float loose = much * much / (much + 0.35);  // weed and rope ends, which bend
	turn -= much * 1.1;
	return p + vec3(sin(turn) * swing.y * 1.7, 0.0,
			sin(turn * 0.71 + 1.3) * swing.y * 0.9 + 0.12 * swing.z) * loose;
}

void vertex() {
	folded = 0.0;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV2.y > 0.0) {
#ifdef CLOTH
		if (UV2.x >= 1.0 && UV2.x < 2.0) {
			// Turn the cloth's face with its folds, so they catch the light.
			float here = canvas(VERTEX, UV2.y);
			vec2 slope = vec2(canvas(VERTEX + vec3(0.1, 0.0, 0.0), UV2.y),
					canvas(VERTEX + vec3(0.0, 0.1, 0.0), UV2.y)) - here;
			folded = clamp((slope.x * 0.8 - slope.y * 0.6) * 24.0, -1.0, 1.0);
			NORMAL = normalize(NORMAL - vec3(slope * 10.0 * NORMAL.z * 2.0, 0.0));
		}
#endif
		VERTEX = swayed(VERTEX, UV2.x, UV2.y);
	}
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

#ifdef NEAR
// Gone by the first, whole by the second, in metres from the camera.
uniform float gone_by = 2.2;
uniform float whole_by = 2.8;
// How far either side of the middle of the picture, where the player is.
uniform float middle = 0.13;
#endif

void fragment() {
#ifdef NEAR
	if (!IN_SHADOW_PASS) {
		vec2 speck = floor(FRAGCOORD.xy);
		if (fract(52.9829189 * fract(dot(speck, vec2(0.06711056, 0.00583715))))
				>= max(smoothstep(gone_by, whole_by, length(VERTEX)),
				smoothstep(middle * 0.6, middle, abs(SCREEN_UV.x - 0.5)))) {
			discard;
		}
	}
#endif
	float out_by = 0.0;
	float lit = reach > 0.0 ? 1.0 : 0.0;
	bool spreading = reach > 0.0 && reach < WHOLE;
	if (spreading) {
		out_by = beyond(spot);
#ifdef CUT
		if ((out_by > 0.0) == (only > 1.5)) {
			discard;
		}
#endif
		lit = 1.0 - smoothstep(-0.5, 0.1, out_by);
	}
	vec4 sheet = texture(paint, UV);
	float open = sheet.g;
	float shut = COLOR.a;
	vec3 tint = COLOR.rgb * 1.6;
	float weathered = smoothstep(0.35, 0.95, shut);

	vec3 fresh = ramp(kept_dark, kept_body, kept_light, sheet.r);
	fresh = mix(fresh, kept_light * 1.12, sheet.b * worn_edges);
	fresh *= mix(vec3(0.3, 0.22, 0.24), vec3(1.0), open);

	vec3 old = ramp(ghost_dark, ghost_body, ghost_light, sheet.r + 0.14 * up * weathered);
	old = mix(old, ghost_light * 1.08, sheet.b * worn_edges * 0.8);
	float clinging = smoothstep(0.0, 0.2, sheet.a - 1.15 + old_paint * (0.3 + 1.9 * (1.0 - weathered) - 0.3 * up));
	// What clings is faded: half its colour has gone.
	vec3 faded = ramp(kept_dark, kept_body, kept_light, sheet.r) * 0.8;
	faded = mix(vec3(dot(faded, vec3(0.3, 0.59, 0.11))), faded, 0.55);
	old = mix(old, faded, clinging * 0.75 * (1.0 - sheet.b));
	old = mix(old, bloom, clamp(smoothstep(0.62, 0.86, 1.0 - sheet.a) * patchy + (1.0 - open) * 0.7 + (1.0 - weathered) * 0.35, 0.0, 1.0) * bloomed);
	old *= mix(vec3(0.2, 0.2, 0.24), vec3(1.0), open);

	if (waterline > 0.0 && spot.y < 3.4) {
		float ragged = (cloud(spot * vec3(1.6, 0.6, 1.6)) - 0.5) * 1.6;
		// A dark wet band just over the sea, fading out above it.
		float wet = smoothstep(0.75, 0.45, spot.y + ragged * 0.2) * 0.75 + clamp((1.3 - spot.y) / 5.0, 0.0, 0.25);
		float weed = smoothstep(2.4, 0.2, spot.y + ragged);
		fresh *= mix(vec3(1.0), vec3(0.45, 0.62, 0.7), wet * waterline);
		old *= mix(vec3(1.0), vec3(0.4, 0.62, 0.5), weed * waterline);
	}
	vec3 colour = mix(old, fresh, lit) * tint;
	colour *= mix(0.85, 1.0, shut);
#ifdef CLOTH
	// Light comes through the cloth as well as off it, so shade both.
	colour *= mix(vec3(1.0), folded > 0.0 ? vec3(1.15, 1.1, 1.0) : vec3(0.42, 0.34, 0.5), abs(folded));
#endif
	ALBEDO = colour;
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = mix(ghost_relief, kept_relief, lit);
	ROUGHNESS = clamp(mix(ghost_rough, kept_rough, lit) - 0.25 * (sheet.r - 0.5) - 0.12 * sheet.b + 0.15 * (1.0 - open), 0.05, 1.0);
	METALLIC = metal * mix(0.4, 1.0, lit);
	SPECULAR = 0.35;
	AO = shut * mix(0.5, 1.0, open);
	AO_LIGHT_AFFECT = 0.3;
	EMISSION = ember.rgb * lit_within * lit;
	if (lit_within > 4.0) {  // a fire is never even; a window is
		float burning = cloud(spot * vec3(9.0, 13.0, 9.0) - vec3(0.0, TIME * 0.7, 0.0));
		EMISSION *= mix(vec3(0.22, 0.05, 0.02), vec3(1.0, 0.8, 0.6), smoothstep(0.25, 0.75, burning)) * tint;
	}
	if (spreading) {
		float edge = exp(-abs(out_by) * mix(2.6, 1.5, lit));
		EMISSION += ember.rgb * edge * mix(0.3, 3.2, lit) * (0.35 + colour);
	}
#ifdef CLOTH
	BACKLIGHT = colour * 0.45;
#endif
#ifdef GLASS
	// Clear face on, silvery at a glance, and only there once it's mended.
	float glancing = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALPHA = mix(see_through, 0.35, glancing) * mix(1.0, 0.5, lit) * (only > 1.5 ? lit : 1.0);
	EMISSION *= 0.15;
	SPECULAR = 0.0;  // or the flame shows as a bright stray sliver
#endif
}
