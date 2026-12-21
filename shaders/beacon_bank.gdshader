shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/fog_banks.gdshaderinc"

// The storm moves this plane across the sea and fades it at the shoreline.
uniform float thickness = 0.;
uniform vec4 colour : source_color;
uniform vec4 sunlit : source_color;
uniform float elapsed = 0.;
varying vec2 metres;

void vertex() {
	metres = VERTEX.xy;
}

vec3 lightning(vec2 p, float age, float seed) {
	if (age <= 0. || age > 1.6) {
		return vec3(0.);
	}
	float flash = smoothstep(0., .13, age) * exp(-3.6 * max(0., age - .13));
	flash *= 1. + .5 * smoothstep(.22, .26, age) * (1. - smoothstep(.3, .45, age));
	vec2 fork = vec2(.04, -.018);
	float arc = bolt(p, vec2(-.125, .042), vec2(0.), seed);
	arc += bolt(p, vec2(0.), fork, seed + 2.);
	arc += bolt(p, fork, vec2(.113, -.083), seed + 6.);
	arc += .55 * bolt(p, fork, vec2(.136, .008), seed + 3.);
	return flash * (vec3(.39, .21, 1.) * exp(-length(p) * 9.)
			+ vec3(1.13, .78, 2.3) * arc);
}

void fragment() {
	// Keep the folds rolling even if the player lingers over a line.
	vec2 p = metres + vec2(0., 30.);
	vec2 drift = vec2(TIME * .095, -TIME * .057);
	vec2 warp = vec2(billows(p * .044 + drift), billows(p * .035 - drift + 4.1)) - .5;
	vec2 q = p + warp * 14.;
	float fold = smoothstep(.2, .8, billows(q * .084 + drift));
	float crest = smoothstep(.5, .85, billows(q * .16 - drift + warp + 9.));
	float edge = 24. + 25. * warp.x + 12. * (fold - .5) - p.y;
	float cover = smoothstep(-5., 6., edge) * (1. - smoothstep(.4, .5, abs(UV.x - .5)));
	vec3 shade = mix(colour.rgb * .5, vec3(.115, .076, .224), fold);
	shade += (sunlit.rgb + vec3(.09, .055, .16)) * crest * (1. - fold * .5);
	shade += vec3(.08, .045, .15) * exp(-abs(edge) * .36);
	shade += lightning((p - vec2(-14., 12.)) / 94., elapsed - 2., 4.);
	shade += lightning((p - vec2(9., 9.)) / vec2(-70., 70.), elapsed - 5.2, 9.);
	shade += lightning((p - vec2(-24., 13.)) / 115., elapsed - 8.3, 13.);
	// Feather the painted edge into the volumetric mist over the waves.
	float foot = smoothstep(0., 8., p.y * (1. + warp.y));
	cover *= foot;
	ALBEDO = shade;
	ALPHA = thickness * cover;
}
