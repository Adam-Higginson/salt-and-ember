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
	vec2 drift = vec2(elapsed * .105, -elapsed * .075) + vec2(1.9, 3.7);
	vec2 warp = vec2(billows(p * .044 + drift), billows(p * .035 - drift + 4.1)) - .5;
	// A low counter-current tears strips from the taller folds.
	vec2 q = p + warp * 14.;
	q.x += sin(q.y * .34 - elapsed * .85) * (1. - smoothstep(1., 14., p.y)) * 6.;
	q.y += 2.4 * sin(p.x * .19 + elapsed - p.y * .26);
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
	// A passing mass interrupts the backlight. Only its broken, submerged
	// upper contour is visible, never a complete silhouette.
	float pass = smoothstep(1.73, 2.17, elapsed) * (1. - smoothstep(2.23, 3.3, elapsed));
	float x = p.x + 7. - 16. * (elapsed - 2.15);
	float ridge = 15. - .022 * x * x + sin(x * .43) * 1.25 + warp.y * 3.;
	float hollow = smoothstep(-1.4, 2.6, ridge - p.y) * smoothstep(1., 11., p.y);
	shade *= 1. - hollow * pass * .92;
	shade *= .45 + .55 * smoothstep(.13, .64, fold + billows(q * .22) * .33);
	// Feather the painted edge into the volumetric mist over the waves.
	float foot = smoothstep(0., 8., p.y * (1. + warp.y));
	cover *= foot;
	ALBEDO = shade;
	ALPHA = thickness * cover;
}
