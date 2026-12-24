shader_type spatial;
// The outside camera lines up in screen space. The glass itself stays fixed to the frame.
// It takes shadows, or lamps on the other floor would shine up through the boards onto it.
render_mode cull_back, fog_disabled;

uniform sampler2D view : source_color, filter_linear, repeat_disable;

uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);

float grain(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void fragment() {
	vec2 ripple = sin(UV.yx * vec2(27.0, 19.0) + sin(UV * 33.0))
			+ 0.35 * sin(UV * 65.0 + UV.yx * 12.0);
	vec2 sample_uv = SCREEN_UV + ripple * vec2(0.00036, 0.00062);
	vec3 outside = texture(view, (sample_uv - crop.xy) / crop.zw).rgb;

	vec2 edges = min(UV, 1.0 - UV);
	float rim = min(edges.x, edges.y);
	float dust = (1.0 - smoothstep(0.0, 0.045, rim)) * (0.24 + 0.4 * grain(floor(UV * 410.0)));
	float glancing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// Broad, soft strokes of reflected light move with the eye across the wavy glass.
	vec2 facing = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL));
	float across = dot(facing, vec2(1.0, -0.46)) + 0.012 * ripple.y;
	float shine = 1.0 - smoothstep(0.015, 0.135, abs(across - 0.28));
	shine += 0.5 * (1.0 - smoothstep(0.0, 0.04, abs(across - 0.44)));

	// Reflected light catches the uneven surface, especially looking across the pane.
	NORMAL = normalize(NORMAL + 0.012 * (TANGENT * ripple.x + BINORMAL * ripple.y));
	ROUGHNESS = 0.32 + 0.4 * dust;
	SPECULAR = 0.45;
	ALBEDO = vec3(0.014, 0.018, 0.022) + vec3(0.27, 0.19, 0.11) * dust;
	EMISSION = outside * vec3(0.96, 0.98, 0.99) * (1.0 - 0.3 * dust - 0.26 * glancing)
			+ glancing * vec3(0.21, 0.24, 0.28)
			+ shine * vec3(0.065, 0.057, 0.045);
}
