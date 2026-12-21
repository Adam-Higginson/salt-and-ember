shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

// A pair of broken links and two tide lines, projected across the facets.
uniform vec3 stone;
uniform float song = 0.0;
varying vec3 offset;

void vertex() {
	offset = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - stone;
}

float link(vec2 p) {
	p.y -= clamp(p.y, -0.088, 0.088);
	return abs(length(p) - 0.093);
}

void fragment() {
	vec2 p = vec2(dot(offset.xz, vec2(-0.347, 0.938)), offset.y - 1.0);
	float grain = sin(p.x * 197.0 + sin(p.y * 133.0)) * sin(p.y * 241.0);
	p += vec2(0.006 * grain, 0.006 * sin(47.0 * p.x));
	vec2 q = mat2(vec2(0.89, -0.456), vec2(0.456, 0.89)) * (p - vec2(0.0, 0.11));
	float d = min(link(q - vec2(0.0, 0.124)), link(q + vec2(0.0, 0.124)));
	float wave = p.y + 0.31 + 0.05 * sin(15.0 * p.x);
	d = min(d, max(abs(abs(wave) - 0.048), abs(p.x) - 0.52));
	vec2 dot_pos = vec2(abs(p.x) - 0.37, p.y - 0.1);
	d = min(d, abs(dot_pos.x) + 0.6 * abs(dot_pos.y));
	float stroke = 1.0 - smoothstep(0.008, 0.019, d + grain * 0.005);
	float chips = smoothstep(-0.76, -0.39, grain);
	ALBEDO = mix(vec3(0.011, 0.018, 0.021), vec3(0.23, 0.58, 0.49),
			chips * stroke * (0.76 + 0.12 * grain + 0.1 * sin(TIME * 2.0)));
	ALPHA = (1.0 - smoothstep(0.02, 0.034, d)) * (0.74 + 0.17 * grain) + 0.16 * exp(-d * 17.0);
	// The two flanking marks answer first, then the chain itself.
	float note = abs(p.x) < 0.25 ? 2.0 : (p.x < 0.0 ? 0.0 : 1.0);
	float response = smoothstep(note, note + 0.55, song);
	EMISSION = vec3(4.0, 1.8, 0.39) * response * (0.35 + 0.65 * stroke);
}
