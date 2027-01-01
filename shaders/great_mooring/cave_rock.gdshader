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
// R the tone of each brush mark, G ragged chips, B the ridge of paint at a mark's edge.
uniform sampler2D dabs : filter_linear_mipmap_anisotropic, repeat_enable;
// Metres of rock to one repeat of the brush marks.
uniform float dab_breadth = 3.1;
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
instance uniform float chisel = 0.12;
// Holds rock back behind what matters more.
instance uniform float dim = 1.0;
// How far the rock goes to black below a high place, so that a drop looks like one.
instance uniform float drown = 0.0;
/** How far the rock has gone from warm brown to the blue-violet of the island's roots. */
instance uniform float chill = 0.0;

// The slabs it is split into: how thick a bed is and how wide a slab, in metres.
uniform float bed_deep = 1.15;
uniform float slab_wide = 2.1;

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

vec2 scatter(vec2 at, float bed) {
	vec3 p = fract(vec3(at.xyx + bed * 17.13) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

// The slab a point belongs to. xy: a number of its own. z: how far to its side, w: how
// far up its bed, both in metres. It is cut in space, not on a face, so it never stretches.
vec4 slab_at(vec3 at, out float thick) {
	float sway = 0.30 * sin(at.x * 0.43 + at.z * 0.31) + 0.17 * sin(at.z * 0.93 - at.x * 0.57 + 1.7)
			+ 0.05 * sin(at.x * 2.9 + at.z * 2.3);
	float up = at.y + sway;
	// Thin beds and thick ones.
	float course = up / bed_deep + 0.24 * sin(up * 1.7);
	float bed = floor(course);
	thick = bed_deep;
	vec2 flat_at = at.xz / slab_wide + vec2(0.06 * sin(at.y * 3.1), 0.06 * sin(at.y * 2.3 + 1.0));
	vec2 cell = floor(flat_at);
	vec2 inside = flat_at - cell;
	float first = 9.0;
	float second = 9.0;
	vec2 own = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 step_to = vec2(float(i), float(j));
			vec2 jog = scatter(cell + step_to, bed);
			float far = length(step_to + jog * 0.9 - inside);
			if (far < first) {
				second = first;
				first = far;
				own = scatter(cell + step_to + 7.7, bed + 3.0);
			} else {
				second = min(second, far);
			}
		}
	}
	return vec4(own, (second - first) * 0.5 * slab_wide, fract(course) * bed_deep);
}

void fragment() {
	vec3 plane_of = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	plane_of *= sign(dot(plane_of, NORMAL));
	NORMAL = normalize(mix(NORMAL, plane_of, chisel * (1.0 - COLOR.g)));
	vec3 n = normalize(facing);
	float thick;
	vec3 dab = around(dabs, vec3(world.x, -world.y, world.z) / dab_breadth, weigh(n));
	// Broken along the brush marks, not ruled.
	vec4 slab = slab_at(world + (dab.grg - 0.5) * vec3(0.34, 0.2, -0.34), thick);
	// Each slab leans its own way, so it takes the light as one broad plane.
	vec3 lean = vec3(slab.x - 0.5, (slab.y - 0.5) * 0.7, fract(slab.x * 7.3) - 0.5) * 0.75;
	// So does each brush mark, a little.
	lean += vec3(dab.r - 0.5, dab.g - 0.5, 0.5 - dab.r) * 0.55;
	lean *= 1.0 - COLOR.g;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(lean, 0.0)).xyz);
	vec3 w = weigh(n);
	vec3 p = vec3(world.x, -world.y, world.z) / breadth;
	// Beds of rock lie nearly level: the painting is tilted and run together at two sizes.
	vec3 near_paint = around(rock, p, w);
	vec3 far_paint = around(rock, p.yzx * 0.37 + 0.31, w.yzx);
	float value = dot(near_paint * 0.65 + far_paint * 0.35, vec3(0.3, 0.59, 0.11));
	value = mix(value * 0.55 + 0.145 + (dab.r - 0.5) * 0.23, value, COLOR.g);
	// Smaller marks where the eye is close enough to want them.
	float close_to = smoothstep(8.0, 2.5, length(VERTEX)) * (1.0 - COLOR.g);
	vec3 small_dab = around(dabs, vec3(world.y, world.x, -world.z) / 0.93, w.yxz);
	value += (small_dab.r - 0.5) * 0.2 * close_to;
	float wash = around(stain, p * 0.6, w).g;
	float open = COLOR.r;
	// Three tones, as a brush would lay them: hollow, body and light, each soft into the next.
	float tone_here = value + (open - 0.5) * 0.09;
	// Softer overhead, where hard-edged patches look like camouflage.
	float over = smoothstep(-0.25, -0.75, n.y);
	float plane = 0.52 * smoothstep(0.17 - 0.09 * over, 0.26 + 0.07 * over, tone_here)
			+ 0.48 * smoothstep(0.29 - 0.05 * over, 0.41 + 0.08 * over, tone_here);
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

	// Split into slabs lying in beds: dark in the crack, a worn light lip along the top,
	// and each slab a tone of its own. Here and there the crack closes up.
	float rough_edge = (dab.g - 0.5) * 0.13;
	float side_far = slab.z + rough_edge;
	float roof_far = thick - slab.w + rough_edge;
	float foot_far = slab.w + rough_edge;
	float upright = (1.0 - smoothstep(0.55, 0.9, abs(n.y))) * (1.0 - COLOR.g);
	float edge_far = min(side_far, mix(9.0, min(roof_far, foot_far), upright));
	float soft = clamp(fwidth(world.x) + fwidth(world.y) + fwidth(world.z), 0.004, 0.3);
	float shut_up = smoothstep(0.02, 0.045, wash + slab.x * 0.02);
	float split = (1.0 - smoothstep(0.015, 0.05 + soft, edge_far)) * (1.0 - COLOR.g) * mix(0.35, 1.0, shut_up);
	paint *= 1.0 + (slab.x - 0.5) * mix(0.5, 0.3, over) * (1.0 - COLOR.g);
	paint *= mix(vec3(1.0), mix(vec3(0.9, 0.96, 1.1), vec3(1.1, 1.0, 0.9), slab.y), 1.0 - COLOR.g);
	// Deep shade under the slab above, light along the lip.
	paint *= 1.0 - 0.34 * smoothstep(0.45, 0.0, foot_far) * upright;
	float lip = smoothstep(0.26, 0.09, roof_far) * smoothstep(0.02, 0.07, roof_far) * upright;
	paint *= 1.0 + 0.55 * lip * smoothstep(0.24, 0.36, value) * open;
	// Knocked off along the edges, where fresh stone shows paler.
	float chip = smoothstep(0.2, 0.1, edge_far) * smoothstep(0.5, 0.58, dab.g) * smoothstep(0.42, 0.5, dab.r);
	paint = mix(paint, deep_lit * mix(1.25, 1.75, slab.y), 0.6 * chip * open * (1.0 - COLOR.g));
	paint *= 1.0 - 0.1 * dab.b * (1.0 - COLOR.g);
	paint *= 1.0 - 0.16 * small_dab.b * close_to;
	paint *= 1.0 - 0.72 * split;

	// Water: in runs down a face, in pools on a floor.
	float level = COLOR.g * smoothstep(0.75, 0.95, n.y);
	// Each face has its runs laid straight on to it, or they bend with every bulge.
	vec2 run_at = w.x > w.z ? vec2(world.z, world.y) : vec2(world.x + 7.3, world.y);
	float run = texture(stain, run_at * vec2(0.6, 0.15) + vec2(0.0, 0.2)).g;
	float steep = smoothstep(0.55, 0.25, abs(n.y)) * smoothstep(0.05, 0.3, abs(w.x - w.z));
	float wet = smoothstep(0.062, 0.03, run) * (1.0 - level) * damp * steep;
	// Broad shallow pools, never a scatter of bright scribbles.
	float lies = texture(stain, world.xz * 0.045 + 0.13).g + (dab.g - 0.5) * 0.012;
	float shore = smoothstep(0.062, 0.044, lies) * level * damp;
	float pool = smoothstep(0.050, 0.041, lies) * level * damp;
	paint *= mix(vec3(1.0), vec3(0.62, 0.64, 0.7), shore);
	paint *= mix(1.0, 0.5, max(wet, pool * 0.6));

	float tuft = around(stain, p * 1.1, w).g;
	float green = smoothstep(0.15, 0.62, n.y + (tuft - 0.05) * 3.0 + (growth - 0.5) * 0.7);
	green *= growth * smoothstep(0.03, 0.055, wash + growth * 0.02) * mix(1.0, 0.35, level);
	paint = mix(paint, mix(moss_dark, moss_light, smoothstep(0.03, 0.07, tuft) * open), green);

	ALBEDO = paint * dim * mix(1.0 - drown, 1.0, smoothstep(-2.0, 5.6, world.y));
	ROUGHNESS = mix(mix(0.92, 0.55, wet), mix(0.2, 0.3, swept), pool);
	SPECULAR = mix(0.18, 0.5, max(wet * 0.4, pool));
	// The painting's own relief, from the side that shows most.
	vec2 at = w.y > max(w.x, w.z) ? p.xz : (w.x > w.z ? p.zy : p.xy);
	vec2 dent = (texture(rock_normal, at).rg * 2.0 - 1.0) * (1.0 - pool) * 0.75 * (1.0 - 0.75 * COLOR.g * swept);
	vec3 side = normalize(cross(NORMAL, abs(NORMAL.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	NORMAL = normalize(NORMAL + side * dent.x + cross(NORMAL, side) * dent.y);
	AO = mix(0.45, 1.0, open);
	AO_LIGHT_AFFECT = 0.35;
}
