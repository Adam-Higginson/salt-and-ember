shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Distances are metres on the bank, with +Z facing out of the swing.
uniform float reach;
uniform float half_angle;
uniform float strike_offset;
uniform float charge;
uniform bool spin = false;
uniform vec2 tip = vec2(0.0, 1.0);
uniform float age = -1.0;
varying vec2 plane;

void vertex() {
	plane = VERTEX.xz;
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 seed = dot(cell, vec2(127.1, 311.7)) + vec4(0.0, 127.1, 311.7, 438.8);
	vec4 n = fract(sin(seed) * 43758.5453);
	return mix(mix(n.x, n.y, f.x), mix(n.z, n.w, f.x), f.y);
}

void fragment() {
	float r = length(plane);
	float grit = noise_at(plane * 21.0) * 0.34 + noise_at(plane * 6.0) * 0.66;
	vec3 amber = vec3(1.0, 0.27, 0.028);
	vec3 ember = vec3(2.5, 1.18, 0.24);
	if (spin) {
		float edge = reach - r;
		float rim = 1.0 - smoothstep(0.012, 0.070, abs(edge));
		float heat = smoothstep(0.0, 1.0, charge);
		vec2 ray = plane / max(r, 0.001);
		float across = tip.x * ray.y - tip.y * ray.x;
		float trail = smoothstep(0.29, 0.99, dot(ray, tip)) * smoothstep(-0.22, 0.0, across);
		trail *= smoothstep(0.55, 1.0, r / reach) * heat;
		float band = 1.0 - smoothstep(0.0, 0.105, abs(edge - (1.0 - heat) * 0.58));
		ALBEDO = mix(amber, ember, clamp(heat * rim + trail, 0.0, 1.0));
		ALPHA = smoothstep(-0.02, 0.012, edge) * smoothstep(0.0, 0.13, charge)
				* clamp(0.08 + 0.08 * grit + rim * (0.46 + heat * 0.33)
				+ 0.32 * band + 0.67 * trail, 0.0, 1.0);
	} else if (age < 0.0) {
		vec2 p = plane + vec2(0.0, strike_offset);
		float d = length(p);
		float edge = min(reach - d, p.y * sin(half_angle) - abs(p.x) * cos(half_angle));
		float rim = 1.0 - smoothstep(0.012, 0.061, abs(edge));
		float heat = smoothstep(0.26, 1.0, charge);
		float ring = 1.0 - smoothstep(0.01, 0.05, abs(r - mix(0.72, 0.09, heat)));
		float core = 1.0 - smoothstep(0.02, 0.45, r);
		float light = max(rim, max(ring, core));
		ALBEDO = mix(amber, ember, light * heat);
		ALPHA = smoothstep(-0.02, 0.015, edge) * smoothstep(0.0, 0.21, charge)
				* (0.12 + heat * 0.21 + 0.64 * light) * (0.62 + 0.54 * grit);
	} else {
		float wave = 2.38 * (1.0 - pow(max(0.0, 1.0 - age / 0.5), 2.0));
		float dust = (1.0 - smoothstep(0.025, 0.27, abs(r - wave + 0.23 * (grit - 0.5))))
				* (1.0 - smoothstep(0.09, 0.5, age)) * grit;
		float angle = atan(plane.y, plane.x + 0.00001);
		float fracture = abs(sin(5.0 * angle + r * 1.7 + (grit - 0.5) * 2.1)) * r;
		float cracks = (1.0 - smoothstep(0.026, 0.105, fracture))
				* (1.0 - smoothstep(0.6, 1.55, r - 0.35 * grit))
				* (1.0 - smoothstep(wave, wave + 0.22, r));
		float flash = (1.0 - smoothstep(0.0, 0.18, age)) * (1.0 - smoothstep(0.0, 0.86, r));
		ALBEDO = mix(mix(ember, amber, smoothstep(0.1, 0.72, age)), vec3(1.1, 0.78, 0.47), dust);
		ALPHA = clamp(flash + dust + cracks * (1.0 - smoothstep(0.35, 1.2, age)), 0.0, 1.0);
	}
}
