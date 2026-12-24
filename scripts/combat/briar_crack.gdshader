shader_type spatial;
// The turf giving way over roots on their way up: cracks run out from the middle, lit from
// below, and a ring closes on them as the time runs out.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float ready = 0.0;
uniform float fade = 1.0;

float hash(float n) { return fract(sin(n * 91.7) * 4375.5); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU + 0.5;
	float crack = 0.0;
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float at = (fi + 0.7 * hash(fi)) / 9.0;
		float bend = 0.035 * sin(r * 17.0 + fi * 2.3) + 0.018 * sin(r * 41.0 + fi);
		float off = abs(fract(a - at - bend + 0.5) - 0.5) * r * 6.0;
		float reach = ready * (0.65 + 0.35 * hash(fi + 3.0));
		crack = max(crack, (1.0 - smoothstep(0.02, 0.16 * (1.15 - r) * smoothstep(0.0, 0.45, r) + 0.021, off)) * step(r, reach));
	}
	float ring = 1.0 - smoothstep(0.0, 0.05, abs(r - mix(0.98, 0.3, ready)));
	float dark = (1.0 - smoothstep(0.1, 0.95, r)) * 0.6 * ready;
	// The hole they come up through opens in the middle.
	float hole = (1.0 - smoothstep(0.16, 0.22, r + 0.03 * sin(a * 40.0))) * smoothstep(0.45, 1.0, ready);
	crack *= 1.0 - hole;
	dark = max(dark, hole);
	vec3 glow = mix(vec3(0.35, 1.5, 1.05), vec3(1.6, 0.52, 0.08), ready);
	ALBEDO = mix(vec3(0.035, 0.022, 0.014), glow, clamp(crack + ring * 0.8, 0.0, 1.0));
	ALPHA = clamp(max(dark, max(crack, ring * 0.75)), 0.0, 1.0) * fade * step(r, 1.0);
}
