// The spyglass's storm (shaders/spyglass_storm.gdshader) stood in a ring all
// round the ship: the same violet shelves curling over one another, with the same
// lightning inside. As the fog clears the ring draws off and sinks, first over the
// bow and last astern, where a bank of it is left standing (storm_wall.gd).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float seconds = 0.0;
uniform float flash = 0.0;
uniform float strike = 0.0;
// How far the storm has drawn off, 0 to 1.
uniform float clearing = 0.0;
// The way it opens, and the way the low sun is: radians round from the bow, to starboard.
uniform float opens_at = -0.45;
uniform float sun_at = -0.83;
// How strongly the great lantern lights the shelves off the bow.
uniform float lantern = 0.0;
// How many of the painting's widths go once round, and how tall one is of the ring.
uniform float around = 7.0;
uniform float tall = 2.5;
uniform float brightness = 0.8;
// Fog so thick in front of it that only its lightning gets through: the fog's
// colour, and how much of it there is.
uniform vec3 veil : source_color = vec3(0.2);
uniform float veiled : hint_range(0.0, 1.0) = 0.0;

varying vec3 ring;

#include "res://shaders/spyglass_clouds.gdshaderinc"

// clouds(), with only as many layers of detail as asked for.
float puffs(vec2 p, int layers) {
	float v = 0.0;
	float a = 0.54;
	for (int i = 0; i < layers; i++) {
		v += a * noise(p);
		p = mat2(vec2(1.61, 1.24), vec2(-1.24, 1.61)) * p + vec2(14.7, 2.3);
		a *= 0.48;
	}
	return v;
}

// One shelf of the storm at p: its colour and how solid it is.
vec4 shelf(vec2 p, float index, float t, float warm, vec3 light) {
	float top = 0.72 - 0.2 * index;
	vec2 q = p - vec2(0.036 * sin(0.43 * t + index), 0.0);
	// The shelf leans and heaves along its length, as the one in the glass does.
	top += 0.34 * (noise(vec2(q.x * 1.15, index * 7.0 + 3.0)) - 0.5);
	float often = 2.1 + 0.55 * index;
	float place = floor(often * q.x + 0.31 * index);
	float ridge = top - 0.098 - q.y;
	vec2 was = q;
	// The curls near enough to matter. No two are the same size, height or
	// tightness, and some hardly turn. Each swells out of the shelf behind it.
	for (float i = place - 1.0; i < place + 1.5; i++) {
		vec2 own = vec2(hash(vec2(i + 90.0, index)), hash(vec2(i + 131.0, index)));
		float wide = mix(0.09, 0.2, own.x);
		vec2 centre = vec2((i + 0.5 + 0.6 * (own.y - 0.5) - 0.31 * index) / often, top - mix(0.05, 0.22, own.y));
		float bulge = wide - length((was - centre) * vec2(0.62, 1.0));
		float meet = max(0.12 - abs(ridge - bulge), 0.0) / 0.12;
		ridge = max(ridge, bulge) + meet * meet * 0.03;
		float turning = mix(0.4, 3.0, own.x * own.y + 0.35 * own.y) + 0.5 * sin(t * 0.71 + own.x * 6.0);
		q = curl(q, centre, wide * 0.8, turning);
	}
	vec2 a = q * vec2(11.0, 12.0) + index * 12.0;
	vec2 flow = vec2(puffs(a * 0.57 + t * 0.093, 4), puffs(a * 0.67 - t * 0.074 + 4.0, 4)) - 0.48;
	float body = puffs(a + flow * 1.58 + vec2(0.17 * t, 0.0), 6);
	float fine = puffs(p * 94.0 + flow * 2.0 + vec2(t * 0.52, 0.0), 3);
	ridge += flow.y * 0.134 + (body - 0.5) * 0.19 + (fine - 0.46) * 0.047;
	float cover = smoothstep(-0.014, 0.022, ridge);
	float crest = exp(-abs(ridge - 0.009) * 30.0);
	float fold = smoothstep(0.2, 0.8, body * 0.82 + fine * 0.38 - 0.09);
	vec3 shade = mix(vec3(0.007, 0.006, 0.023), vec3(0.039, 0.027, 0.087), fold);
	shade *= 0.96 - 0.11 * index;
	shade += (0.73 * crest + 0.23 * fold * fold) * mix(vec3(0.092, 0.067, 0.16), vec3(0.89, 0.28, 0.128), warm);
	shade += vec3(0.36, 0.082, 0.04) * warm * warm * (0.4 + 0.6 * fold);
	shade += light * (0.19 + fold * 0.86 + crest * 0.45);
	return vec4(shade, cover);
}

// A narrow, broken thread of lightning from a to b.
float thread(vec2 p, vec2 a, vec2 b, float seed) {
	vec2 dir = b - a;
	float u = clamp(dot(p - a, dir) / dot(dir, dir), 0.0, 1.0);
	float offset = (clouds(vec2(u * 7.0, seed)) - 0.5) * 0.29 * length(dir);
	vec2 d = p - mix(a, b, u) - normalize(vec2(-dir.y, dir.x)) * offset * sin(PI * u);
	float dist = length(d);
	return 0.96 * exp(-dist * 1010.0) + 0.22 * exp(-dist * 176.0) + 0.14 * exp(-dist * 54.0);
}

// The three shelves at p, the nearest first, so what it hides is never worked out.
vec4 storm(vec2 p, float warm, vec3 light) {
	vec4 seen = vec4(0.0);
	for (int i = 2; i >= 0; i--) {
		vec4 layer = shelf(p, float(i), seconds * (0.52 + 0.21 * float(i)), warm, light);
		seen += vec4(layer.rgb, 1.0) * layer.a * (1.0 - seen.a);
		if (seen.a > 0.99) {
			break;
		}
	}
	return seen;
}

void vertex() {
	ring = VERTEX;
}

void fragment() {
	float round_to = atan(ring.x, -ring.z);
	vec2 p = vec2(round_to / TAU * around, ring.y * tall);
	float low = p.y;
	// No two stretches stand as high.
	p.y += 0.16 - 0.1 * sin(round_to * 2.0 + 1.1) - 0.07 * sin(round_to * 5.0 + 0.4);
	float ahead = 0.5 + 0.5 * cos(round_to - opens_at);
	p.y += clearing * mix(0.2, 1.25, smoothstep(0.12, 0.7, ahead));
	if (p.y > 1.15 && veiled <= 0.0) {
		discard;
	}
	float sunward = 0.5 + 0.5 * cos(round_to - sun_at);
	float by_lantern = exp(-round_to * round_to * 3.0) * exp(-low * 4.0);
	float warm = clamp(clearing * (0.1 + 0.75 * sunward * sunward) + lantern * 0.55 * by_lantern, 0.0, 1.0);

	// The strike goes off in a new place each time.
	float strike_at = (fract(strike * 0.381 + 0.06) - 0.5) * around;
	vec2 v = vec2(p.x - strike_at, p.y - 0.34 - 0.06 * sin(strike * 5.0));
	v.x -= around * round(v.x / around);
	vec3 light = vec3(0.39, 0.21, 1.0) * flash * exp(-length(v * vec2(6.0, 9.0))) * 0.84;

	vec4 seen = storm(p, warm, light);
	// Right astern the two ends of the painting melt into each other.
	float seam = smoothstep(around * 0.5 - 0.35, around * 0.5, p.x);
	if (seam > 0.0) {
		seen = mix(seen, storm(p - vec2(around, 0.0), warm, light), seam);
	}
	if (seen.a < 0.004 && veiled <= 0.0) {
		discard;
	}
	vec3 colour = seen.rgb / max(seen.a, 0.004) * brightness;
	if (flash > 0.001 && abs(v.x) < 0.4) {
		float seed = strike * 37.0 + 7.0;
		vec2 fork = vec2(0.057, 0.032 + 0.022 * sin(strike * 3.7));
		float arc = thread(v, vec2(-0.112, -0.037 + 0.056 * sin(strike * 2.4)), vec2(0.0), seed);
		arc += thread(v, vec2(0.0), fork, seed + 2.0);
		arc += thread(v, fork, vec2(0.105, 0.115 + 0.059 * sin(strike * 1.5)), seed + 6.0);
		arc += 0.55 * thread(v, fork, vec2(0.152, 0.027 + 0.073 * cos(strike * 2.7)), seed + 3.0);
		arc += 0.39 * thread(v, vec2(0.0), vec2(-0.052, 0.05 + 0.024 * cos(strike * 2.0)), seed + 5.0);
		colour += vec3(1.13, 0.78, 2.3) * flash * flash * arc;
	}
	// A paler breath of mist where it stands in the sea.
	colour += vec3(0.052, 0.03, 0.085) * exp(-max(low, 0.0) * 14.0) * brightness;
	float hidden = veiled * (1.0 - 0.35 * flash);
	ALBEDO = mix(colour, veil, hidden);
	ALPHA = mix(seen.a * smoothstep(-0.02, 0.05, low), 1.0, veiled);
}
