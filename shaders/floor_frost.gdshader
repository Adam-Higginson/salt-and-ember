shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Frost feathering across the floorboards towards something warm (#834).

uniform float amount : hint_range(0.0, 1.0) = 0.0;
varying vec2 place;

vec2 spot(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5);
}

float veins(vec2 p) {
	vec2 cell = floor(p);
	vec2 inside = fract(p);
	float near = 8.0;
	float next = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 to = vec2(float(x), float(y));
			float gap = length(to + spot(cell + to) - inside);
			if (gap < near) {
				next = near;
				near = gap;
			} else if (gap < next) {
				next = gap;
			}
		}
	}
	return 1.0 - smoothstep(0.0, 0.13, next - near);
}

void vertex() {
	place = UV;
}

void fragment() {
	// It starts at the far edge (v = 0) and comes towards you.
	float ragged = veins(place * 6.0) * 0.12 + sin(place.x * 17.0) * 0.03;
	float edge = amount * 1.1 - place.y + ragged;
	float here = smoothstep(0.0, 0.16, edge);
	float side = smoothstep(0.0, 0.2, place.x) * smoothstep(1.0, 0.8, place.x);
	float lace = max(veins(place * 26.0) * 0.8, veins(place * 61.0) * 0.5) * smoothstep(0.1, 0.8, veins(place * 7.0) + here * 0.55);
	ALBEDO = vec3(0.72, 0.86, 1.0);
	EMISSION = vec3(0.09, 0.14, 0.2) * lace;
	ROUGHNESS = 0.3;
	ALPHA = here * side * (0.1 + lace * 0.75);
}
