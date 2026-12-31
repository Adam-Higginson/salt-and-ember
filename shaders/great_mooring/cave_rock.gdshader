// The living rock under the island (scripts/great_mooring/cave.gd). The island's own
// painted rock is laid over the world from three sides, so nothing stretches and one
// room's paint runs into the next. Then: indigo in the hollows, warmer on the planes
// that stand proud, water running down the faces and lying on the floor, and moss on
// what faces up where there is daylight to feed it.
// COLOR.r is how open a place is (0 in a hollow, 1 standing proud), COLOR.g is 1 on
// a floor people walk on. COLOR.b is the tone of the boulder it belongs to.
shader_type spatial;

uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 hollow : source_color = vec3(0.15, 0.12, 0.15);
uniform vec3 shade : source_color = vec3(0.38, 0.33, 0.33);
uniform vec3 lit : source_color = vec3(0.72, 0.62, 0.52);
uniform vec3 moss_dark : source_color = vec3(0.12, 0.2, 0.12);
uniform vec3 moss_light : source_color = vec3(0.36, 0.44, 0.17);
// Metres of rock to one repeat of the painting.
uniform float breadth = 3.6;
// How much moss, and how wet.
instance uniform float growth = 0.25;
instance uniform float damp = 0.55;
instance uniform float sharp = 3.0;
instance uniform float swept = 0.0;
// How far it is split in flat planes, each taking the light its own way.
instance uniform float chisel = 0.7;
// Holds rock back behind what matters more.
instance uniform float dim = 1.0;
// How far the rock goes to black below a high place, so that a drop looks like one.
instance uniform float drown = 0.0;
/** How far the rock has gone from warm brown to the blue-violet of the island's roots. */
instance uniform float chill = 0.0;

varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 weigh(vec3 n) {
	vec3 w = pow(abs(n), vec3(sharp));
	return w / (w.x + w.y + w.z);
}

vec3 around(sampler2D paint, vec3 p, vec3 w) {
	return texture(paint, p.zy).rgb * w.x + texture(paint, p.xz).rgb * w.y
			+ texture(paint, p.xy).rgb * w.z;
}

void fragment() {
	vec3 plane_of = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	plane_of *= sign(dot(plane_of, NORMAL));
	NORMAL = normalize(mix(NORMAL, plane_of, chisel * (1.0 - COLOR.g)));
	vec3 n = normalize(facing);
	vec3 w = weigh(n);
	vec3 p = vec3(world.x, -world.y, world.z) / breadth;
	// Beds of rock lie nearly level: the painting is tilted and run together at two sizes.
	vec3 near_paint = around(rock, p, w);
	vec3 far_paint = around(rock, p.yzx * 0.37 + 0.31, w.yzx);
	float value = dot(near_paint * 0.65 + far_paint * 0.35, vec3(0.3, 0.59, 0.11));
	float wash = around(stain, p * 0.6, w).g;
	float open = COLOR.r;
	// Three tones, as a brush would lay them: hollow, body and light, each soft into the next.
	float tone_here = value + (open - 0.5) * 0.09;
	float plane = 0.52 * smoothstep(0.17, 0.26, tone_here) + 0.48 * smoothstep(0.29, 0.41, tone_here);
	plane = mix(plane, 0.5, COLOR.g * swept * 0.7);
	vec3 deep_shade = mix(shade, vec3(0.085, 0.085, 0.15), chill);
	vec3 deep_lit = mix(lit, vec3(0.27, 0.27, 0.40), chill);
	vec3 paint = mix(deep_shade, deep_lit, plane) * (1.0 - 0.22 * COLOR.g * swept);
	// Neighbouring planes lean warm and cool, as a brush would have them.
	paint *= mix(vec3(0.86, 0.92, 1.1), vec3(1.09, 1.0, 0.9), smoothstep(0.22, 0.34, dot(far_paint, vec3(0.33))));
	float tone = COLOR.b;
	paint *= mix(1.0, mix(0.7, 1.22, tone), 1.0 - COLOR.g);
	paint *= mix(vec3(1.0), mix(vec3(1.05, 0.96, 1.06), vec3(1.04, 1.0, 0.9), fract(tone * 7.0)), 1.0 - COLOR.g);
	paint = mix(hollow, paint, smoothstep(0.18, 0.62, open));
	// A stroke of light along whatever faces up.
	paint *= 1.0 + 0.32 * smoothstep(0.15, 0.8, n.y) * (1.0 - COLOR.g) * open;

	// Split along its beds, dark in the crack with a worn lip under it.
	// It wanders by a wave and not by the painting, whose few steps of grey would show.
	float along = world.x * 0.83 + world.z;
	float bed = world.y * 1.35 + 0.34 * sin(along * 0.9 + world.y * 0.6) + 0.13 * sin(along * 2.7 + 1.3)
			+ 0.05 * sin(along * 7.1 - world.y * 3.0) + 0.02 * sin(along * 17.0);
	float gape = abs(fract(bed) - 0.5) * 2.0;
	float split = smoothstep(0.9, 0.985, gape) * (1.0 - COLOR.g) * smoothstep(0.24, 0.36, value);
	paint *= 1.0 - 0.55 * split;
	paint *= 1.0 + 0.3 * smoothstep(0.74, 0.88, gape) * (1.0 - split) * (1.0 - COLOR.g) * open;
	// Salt, dried white where the water has been.
	float salt = smoothstep(0.075, 0.1, texture(stain, vec2(world.x + world.z, world.y * 0.22) * 0.31).g);
	paint = mix(paint, vec3(0.62, 0.6, 0.62), 0.22 * salt * damp * open * (1.0 - COLOR.g));

	// Water: in runs down a face, in pools on a floor.
	float level = COLOR.g * smoothstep(0.75, 0.95, n.y);
	// Each face has its runs laid straight on to it, or they bend with every bulge.
	vec2 run_at = w.x > w.z ? vec2(world.z, world.y) : vec2(world.x + 7.3, world.y);
	float run = texture(stain, run_at * vec2(0.55, 0.045) + vec2(0.0, 0.2)).g;
	float steep = smoothstep(0.55, 0.25, abs(n.y)) * smoothstep(0.05, 0.3, abs(w.x - w.z));
	float wet = smoothstep(0.062, 0.03, run) * (1.0 - level) * damp * steep;
	float pool = smoothstep(0.052, 0.036, wash) * level * damp;
	paint *= mix(1.0, 0.5, max(wet, pool));

	float tuft = around(stain, p * 1.1, w).g;
	float green = smoothstep(0.15, 0.62, n.y + (tuft - 0.05) * 3.0 + (growth - 0.5) * 0.7);
	green *= growth * smoothstep(0.03, 0.055, wash + growth * 0.02) * mix(1.0, 0.35, level);
	paint = mix(paint, mix(moss_dark, moss_light, smoothstep(0.03, 0.07, tuft) * open), green);

	ALBEDO = paint * dim * mix(1.0 - drown, 1.0, smoothstep(-2.0, 5.6, world.y));
	ROUGHNESS = mix(mix(0.92, 0.55, wet), mix(0.08, 0.25, swept), pool);
	SPECULAR = mix(0.18, 0.5, max(wet * 0.4, pool));
	// The painting's own relief, from the side that shows most.
	vec2 at = w.y > max(w.x, w.z) ? p.xz : (w.x > w.z ? p.zy : p.xy);
	vec2 dent = (texture(rock_normal, at).rg * 2.0 - 1.0) * (1.0 - pool) * 0.75;
	vec3 side = normalize(cross(NORMAL, abs(NORMAL.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	NORMAL = normalize(NORMAL + side * dent.x + cross(NORMAL, side) * dent.y);
	AO = mix(0.45, 1.0, open);
	AO_LIGHT_AFFECT = 0.35;
}
