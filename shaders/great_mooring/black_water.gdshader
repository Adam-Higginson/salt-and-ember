shader_type spatial;
render_mode specular_schlick_ggx;
// Still, deep water under the great chain. The lanterns draw gold streaks on
// it. Rings run out from the chain, over the only teal light in the room.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.012, 0.018, 0.05);
uniform vec3 glow : source_color = vec3(0.04, 0.62, 0.66);
uniform vec2 centre = vec2(0.0, -8.0);
// 0 asleep, 1 answering: how strongly the rings run.
uniform float stir : hint_range(0.0, 1.0) = 0.25;
// Lower where people wade, or every lamp draws worms round them.
uniform float crests : hint_range(0.0, 1.0) = 1.0;
uniform float rough : hint_range(0.0, 1.0) = 0.16;
uniform float shine : hint_range(0.0, 1.0) = 0.6;

// 0 long folds, 1 small even ripples, for a pool that somebody wades through.
uniform float even : hint_range(0.0, 1.0) = 0.0;
// How much froth gathers wherever something stands in the water.
uniform float foam : hint_range(0.0, 1.0) = 0.0;
// Whoever is wading: froth is for stone, and on a body it is a white patch.
uniform vec2 wader = vec2(1000.0);
uniform sampler2D depth_picture : hint_depth_texture, filter_nearest;

varying vec2 at;

float height(vec2 p) {
	float t = TIME * 0.012;
	float still = texture(noise, p * vec2(0.02, 0.05) + vec2(t, -t * 0.7)).r;
	still += 0.5 * texture(noise, p * vec2(0.05, 0.14) - vec2(t * 1.3, t)).r;
	float small = texture(noise, p * 0.045 + vec2(t * 2.0, t)).r * 0.8
			+ texture(noise, p.yx * 0.08 - vec2(t, t * 2.2)).r * 0.4;
	still = mix(still, small, even);
	float r = length(p - centre);
	float ring = sin(r * 4.2 - TIME * 2.4) * exp(-r * 0.24) * smoothstep(1.0, 3.0, r);
	return still * 0.32 + ring * 0.075 * stir;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float e = 0.12;
	float h = height(at);
	vec3 n = normalize(vec3(h - height(at + vec2(e, 0.0)), e, h - height(at + vec2(0.0, e))));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float r = length(at - centre);
	// Broad soft folds, with a thin bright line only where one turns over.
	float slope = length(n.xz);
	float crest = smoothstep(0.1, 0.4, slope) * 0.35 + smoothstep(0.3, 0.42, slope) * 0.4;
	float pool = exp(-r * r * 0.03) + 0.12 * exp(-r * r * 0.004);
	ALBEDO = deep;
	if (foam > 0.0) {
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_picture, SCREEN_UV).r, 1.0);
		// Straight down, not along the view, or a leg under the water is drawn in froth.
		float gap = max((INV_VIEW_MATRIX * vec4(VERTEX - behind.xyz / behind.w, 0.0)).y, 0.0);
		float broken = texture(noise, at * 0.13 + TIME * vec2(0.02, -0.014)).r;
		float edge = smoothstep(0.09, 0.0, gap + (broken - 0.42) * 0.22);
		edge *= mix(0.1, 1.0, smoothstep(0.55, 0.85, distance(at, wader)));
		ALBEDO = mix(ALBEDO, vec3(0.34, 0.5, 0.54), edge * foam);
	}
	EMISSION = glow * pool * (0.12 + 0.55 * crest * crests) * (0.7 + 0.5 * stir);
	ROUGHNESS = rough;
	SPECULAR = shine;
}
