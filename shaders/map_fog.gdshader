shader_type canvas_item;
render_mode unshaded;

// The fog that hems the island in, over the sea and the relief and under
// the ink: violet banks that drift and flicker with lightning, in the
// palette and rhythm of the storm in the spyglass (spyglass_storm). It lies
// in the same projected metres as the sea, so it stays put as the map pans,
// and its own clock runs while the game is paused behind the map.

float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	vec2 i = floor(p);
	return mix(mix(grain(i), grain(i + vec2(1,0)), f.x),
			mix(grain(i + vec2(0,1)), grain(i + 1.), f.x), f.y);
}

float billows(vec2 p) {
	return noise(p) * .5 + noise(p * 2.1 + 7.3) * .3 + noise(p * 4.3 + 1.7) * .2;
}

uniform vec2 centre;
uniform vec2 span;
// The clear water round the island, in projected metres.
uniform vec2 clearing_centre;
uniform vec2 clearing_radii;
// The fog parts round the two offshore miniatures, so they stay in view.
uniform vec2 ship;
uniform vec2 balloon;
uniform float pocket = 30.;
// The offshore beacon holds the fog back while it burns (0 dark, 1 lit).
uniform vec2 beacon;
uniform float beacon_light = 0.;
uniform float beacon_reach = 30.;
// How thick the mist is at the very edge of the page, wherever it looks.
uniform float page_mist = .62;
// Seconds between strikes, on average.
uniform float strike_gap = 7.4;

float soft_min(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.) / k;
	return min(a, b) - h * h * k * .25;
}


// A thin, broken bolt from a to b. Distances are in page heights, so it is
// a fine streak on screen at any zoom.
float bolt(vec2 p, vec2 a, vec2 b, float seed) {
	vec2 dir = b - a;
	float u = clamp(dot(p - a, dir) / dot(dir, dir), 0., 1.);
	float offset = (noise(vec2(u * 7., seed)) - .5) * .35 * length(dir);
	vec2 d = p - mix(a, b, u) - normalize(vec2(-dir.y, dir.x)) * offset * sin(PI * u);
	float dist = length(d);
	return .9 * exp(-dist * 900.) + .25 * exp(-dist * 160.) + .12 * exp(-dist * 48.);
}

void fragment() {
	vec2 p = centre + (UV - .5) * span;
	float t = TIME;
	vec2 drift = vec2(t * .55, t * -.18);
	// Banks curl into each other: the outline is warped by its own noise.
	vec2 warp = vec2(billows(p * .021 + drift * .02), billows(p * .021 - drift * .02 + 4.1)) - .5;
	vec2 q = (p + warp * 34.) - clearing_centre;
	float reach = length(q / clearing_radii);
	// The beacon breathes and holds the fog back: the clear water runs out
	// along the chain to it and opens wide round its light.
	float to_beacon = length(p + warp * 12. - beacon);
	float held = beacon_reach * (1. + .05 * sin(t * 1.3) + .03 * sin(t * 3.1 + 1.));
	vec2 lane = beacon - clearing_centre;
	vec2 along = p + warp * 20. - clearing_centre;
	float u = clamp(dot(along, lane) / dot(lane, lane), 0., 1.);
	float width = mix(clearing_radii.x * .5, held * 1.1, u * u);
	float light = min(length(along - lane * u) / width, to_beacon / (held * 1.25));
	reach = mix(reach, soft_min(reach, light, .35), beacon_light);
	float banks = billows(p * .034 + drift * .03);
	float fog = smoothstep(1., 1.5, reach + (banks - .5) * .45);
	float wisp = (banks - .5) * pocket * .6;
	fog *= smoothstep(pocket * .55, pocket * 1.25, length(p + warp * 10. - ship) + wisp);
	fog *= smoothstep(pocket * .55, pocket * 1.25, length(p + warp * 10. - balloon) + wisp);
	// The page's own border is never quite clear.
	vec2 border = min(UV, 1. - UV) * vec2(span.x / span.y, 1.);
	float edge = 1. - smoothstep(.0, .2, min(border.x, border.y) + (banks - .5) * .09);
	fog = max(fog, pow(edge, 1.6) * page_mist);

	float fold = smoothstep(.2, .8, billows(p * .045 + drift * .04 + warp * .8));
	float crest = smoothstep(.5, .85, billows(p * .06 - drift * .03 + warp * 1.2 + 9.));
	vec3 colour = mix(vec3(.17, .14, .27), vec3(.34, .29, .48), fold);
	colour += vec3(.24, .21, .32) * crest * (1. - fold * .5);
	// Darker the further out it goes: nothing lies beyond.
	colour *= 1. - .35 * smoothstep(1.3, 2.3, reach);

	// A strike every few seconds, somewhere new in the ring: a quick rise
	// and a long fade, as in the spyglass.
	float index = floor(t / strike_gap);
	float age = t - index * strike_gap - grain(vec2(index, 3.)) * 2.;
	float flash = smoothstep(0., .13, age) * exp(-3.6 * max(0., age - .13));
	flash *= 1. + .5 * smoothstep(.22, .26, age) * (1. - smoothstep(.3, .45, age));
	float angle = grain(vec2(index, 11.)) * TAU;
	vec2 source = clearing_centre + clearing_radii * 1.4 * vec2(cos(angle), sin(angle));
	vec2 page_at = (p - source) / span.y;
	float bloom = exp(-length((p - source) / clearing_radii) * 3.5);
	colour += vec3(.39, .21, 1.) * flash * bloom * 1.3 * fog;
	if (flash > .001) {
		vec2 tilt = vec2(cos(angle + 1.6), sin(angle + 1.6));
		vec2 from = -tilt * .09;
		vec2 fork = tilt * .02 + vec2(-tilt.y, tilt.x) * .025;
		float arc = bolt(page_at, from, vec2(0.), index);
		arc += bolt(page_at, vec2(0.), fork, index + 2.);
		arc += bolt(page_at, fork, tilt * .1, index + 6.);
		arc += .5 * bolt(page_at, fork, fork + vec2(-tilt.y, tilt.x) * .06, index + 3.);
		colour += vec3(1.13, .78, 2.3) * flash * arc * 1.6 * fog;
	}
	// The fog it holds back is lit warm from inside, and the water under
	// it glows round a bright point of flame.
	float rim = exp(-max(0., to_beacon - held) / (held * .9));
	colour = mix(colour, vec3(.98, .70, .36), rim * beacon_light * .6);
	vec2 near = (p - beacon) / span.y;
	float core = length(near);
	float flicker = 1. + .12 * sin(t * 9.) * sin(t * 5.3 + 2.);
	// A point of flame with four soft rays, as a lamp is drawn on a chart.
	float rays = exp(-abs(near.x) * 700. - abs(near.y) * 62.) + exp(-abs(near.y) * 700. - abs(near.x) * 62.);
	float spark = (exp(-core * 115.) + .55 * rays) * flicker;
	float glow = beacon_light * (spark + .45 * exp(-core * 28.) + .2 * exp(-to_beacon / held * 1.7));
	vec3 flame = mix(vec3(1., .64, .28), vec3(1., .96, .82), clamp(spark, 0., 1.));
	float fleck = grain(floor(FRAGCOORD.xy)) - .5;
	float cover = clamp(fog, 0., .95);
	float alpha = clamp(cover + glow * (1. - cover), 0., .97);
	vec3 lit = (colour * cover + flame * glow * (1. - cover)) / max(alpha, .001);
	COLOR = vec4(lit + fleck * .03, alpha);
}
