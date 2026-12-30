// The sea's surface at one spot (#1143): the same layers the sea's vertices are moved by, turned
// round to answer "how high is it here?", as Waves.height_at does for the game.
uniform int wave_count = 0;
uniform vec4 wave_a[4];
uniform vec4 wave_b[4];
uniform float wave_time = 0.0;
uniform vec4 calm_pools[4];
uniform sampler2D bed_map : repeat_disable, filter_linear;
#include "res://shaders/reef/reef_surf.gdshaderinc"

float waves_left(vec2 spot) {
	float still = 0.0;
	for (int i = 0; i < calm_pools.length(); i++) {
		if (calm_pools[i].w > 0.0) {
			still = max(still, 1.0 - smoothstep(calm_pools[i].z, calm_pools[i].w,
					distance(spot, calm_pools[i].xy)));
		}
	}
	vec2 uv = (spot + vec2(128.5)) / vec2(256.0, 384.0);
	float shoal = any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))
			? 0.0 : textureLod(bed_map, uv, 0.0).g;
	return mix(1.0, 0.06, still) * mix(1.0, 0.22, shoal);
}

// Height (x) and slope (y, z) at [spot].
vec3 surface_shape(vec2 spot) {
	float left = waves_left(spot);
	vec2 from = spot;
	for (int pass = 0; pass < 2; pass++) {
		vec2 side = vec2(0.0);
		for (int i = 0; i < wave_count; i++) {
			float phase = wave_a[i].z * (dot(wave_a[i].xy, from) - wave_a[i].w * wave_time);
			side += wave_a[i].xy * wave_b[i].y * wave_b[i].x * left * cos(phase);
		}
		from = spot - side;
	}
	vec3 got = vec3(0.0);
	for (int i = 0; i < wave_count; i++) {
		float phase = wave_a[i].z * (dot(wave_a[i].xy, from) - wave_a[i].w * wave_time);
		float tall = wave_b[i].x * left;
		got.x += tall * sin(phase);
		got.yz += wave_a[i].xy * tall * wave_a[i].z * cos(phase);
	}
	float rolling = surf_at(spot).level;
	got.x += rolling;
	got.yz += surf_slope(spot, rolling);
	return got;
}

float surface_at(vec2 spot) {
	return surface_shape(spot).x;
}

// How far under the water this pixel's own bit of the lens is, in metres. [ahead] is how squarely
// the look goes forward, 1 in the middle of the picture. A hand's width out, so the line has depth.
float lens_under(vec3 eye, vec3 ray, float ahead) {
	vec3 glass = eye + ray * 0.11 / max(ahead, 0.2);
	return surface_at(glass.xz) - glass.y;
}
