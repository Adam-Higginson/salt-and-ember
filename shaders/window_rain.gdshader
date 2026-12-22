shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Rain lashing the outside of a pane, seen from the room (#834): drops that
// stick and then run, the wet they drag behind them, and sheets of it thrown by
// the gusts. Each drop bends what is behind it, and the lightning catches it.

uniform sampler2D behind : hint_screen_texture, filter_linear, repeat_disable;
uniform float brightness = 0.25;
uniform vec2 pane = vec2(1.0, 1.0);

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash2(cell), hash2(cell + vec2(1, 0)), f.x),
			mix(hash2(cell + vec2(0, 1)), hash2(cell + vec2(1, 1)), f.x), f.y);
}

// Drops running down their own lanes. xy is the way the surface leans, z how
// much water is there. [at] is in metres, y downwards.
vec3 runs(vec2 at, float lanes, float seed) {
	// The wind leans on them.
	at.x -= at.y * 0.10;
	float lane = floor(at.x * lanes);
	float r = hash(lane * 1.7 + seed);
	float apart = 0.34 + 0.5 * hash(lane * 2.9 + seed);
	// It sticks, then runs.
	float t = TIME * (0.8 + 0.7 * r) + r * 40.0;
	float gone = (0.32 + 0.75 * r * r) * (t + 0.55 * sin(t * 1.9) * sin(t * 0.7));
	float y = (at.y - gone) / apart + r * 7.0;
	float r2 = hash(floor(y) * 3.1 + lane * 7.7 + seed);
	float x = fract(at.x * lanes) - 0.5 - (r2 - 0.5) * 0.45 - 0.09 * sin(at.y * 23.0 + r2 * 20.0);
	vec2 d = vec2(x / lanes, (fract(y) - 0.84) * apart);
	float size = (0.13 + 0.13 * r2) / lanes;
	float head = smoothstep(size, size * 0.3, length(d * vec2(1.0, 0.66)));
	float tail = smoothstep(size * 0.62, size * 0.1, abs(d.x)) * step(d.y, 0.0)
			* smoothstep(-0.7 * apart, 0.0, d.y);
	// Left behind in beads.
	tail *= 0.35 + 0.65 * smoothstep(0.25, 0.7, noise(vec2(lane * 9.0, at.y * 95.0)));
	float there = step(0.22, r2);
	return vec3(d / size * (head + 0.5 * tail), head + 0.55 * tail) * there;
}

// Small ones that sit where they landed, until the next lands on them.
vec3 beads(vec2 at, float across, float seed) {
	vec2 cell = floor(at * across);
	float r = hash2(cell + seed);
	float age = fract(TIME * (0.5 + r) * 0.6 + r * 17.0);
	vec2 d = fract(at * across) - 0.5 - (vec2(r, hash2(cell - seed)) - 0.5) * 0.6;
	float size = 0.10 + 0.17 * fract(r * 31.0);
	float drop = smoothstep(size, size * 0.4, length(d)) * smoothstep(1.0, 0.75, age)
			* step(0.45, fract(r * 57.0));
	return vec3(d / size * drop, drop);
}

void fragment() {
	vec2 at = UV * pane;
	vec3 water = runs(at, 15.0, 1.0) + runs(at + 0.31, 27.0, 7.0) + 0.8 * runs(at + 0.77, 44.0, 3.0)
			+ 0.75 * beads(at, 46.0, 5.0) + 0.6 * beads(at + 0.4, 83.0, 11.0);
	// A gust throws a sheet of it across the glass.
	float gust = smoothstep(0.35, 0.8, noise(vec2(TIME * 0.55, 3.0)));
	float sheet = smoothstep(0.62, 0.95, noise(vec2(at.x * 26.0 - at.y * 5.0, at.y * 2.4 - TIME * 4.6)))
			* gust;
	float wet = clamp(water.z, 0.0, 1.0);
	vec3 seen = texture(behind, SCREEN_UV - water.xy * 0.011).rgb;
	// Lit from above, so each drop is bright at its foot and dark at its head.
	float glint = pow(clamp(dot(water.xy, normalize(vec2(0.35, 1.0))), 0.0, 1.0), 2.0);
	float rim = wet * (1.0 - wet) * 4.0;
	vec3 sky = vec3(0.62, 0.76, 1.0) * brightness;
	ALBEDO = mix(sky, seen * 0.82 + sky * (0.10 + 0.95 * glint + 0.22 * rim), step(0.02, wet));
	ALPHA = clamp(wet * 0.92 + sheet * 0.2 * (1.0 - wet), 0.0, 1.0);
}
