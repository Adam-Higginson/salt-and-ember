shader_type spatial;
// Four handmade panes share one live view. Each bend stays fixed in its pane as the eye moves.
render_mode cull_back, shadows_disabled, fog_disabled;

uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);

float grain(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void fragment() {
	vec2 cell = floor(UV * 2.0);
	vec2 q = fract(UV * 2.0);
	float seed = dot(cell, vec2(2.4, 4.7)) + 0.54;
	vec2 p = q + vec2(seed, seed * 0.63);
	vec2 edges = min(q, 1.0 - q);
	float rim = min(edges.x, edges.y);
	float lip = 1.0 - smoothstep(0.04, 0.18, rim);
	float flow = p.x * 8.0 + sin(p.y * 5.0 + seed) * 1.1 + cos(6.0 * p.x + p.y * 3.0) * 0.47;
	vec2 bends = vec2(sin(7.0 * p.y + 2.0 * cos(4.0 * p.x)) + 0.54 * cos(flow * 1.42),
			sin(flow) + 0.38 * sin(16.0 * p.x + 7.0 * p.y) + 0.21 * cos(p.y * 22.0 + flow));
	bends += (q - 0.5) * lip * 2.3 + 0.45 * vec2(sin(seed), cos(seed * 2.0));
	bends += 0.115 * sin(p * 39.0 + 2.0 * sin(p.yx * 11.0)) + 0.057 * cos(87.0 * p.yx + sin(p * 29.0));

	// Sparse bubbles, offset so the spacing is uneven.
	vec2 grid = p * vec2(8.0, 6.0);
	vec2 rel = fract(grid) - 0.5 + 0.24 * sin(floor(grid).yx * 27.0);
	float bubble = length(rel * vec2(1.0, 0.64));
	float spot = (1.0 - smoothstep(0.025, 0.055, bubble)) * step(0.84, grain(floor(grid)));
	bends += 16.0 * rel * spot;
	vec2 offset = vec2(0.006, 0.011) * bends;
	vec2 sample_uv = clamp(SCREEN_UV + offset, crop.xy + 0.001, crop.xy + crop.zw - 0.001);
	vec3 outside = texture(view, (sample_uv - crop.xy) / crop.zw).rgb;

	vec2 facing = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL));
	float across = dot(facing, vec2(1.0, -0.46)) + 0.037 * bends.y + 0.04 * sin(seed);
	float shine = 1.0 - smoothstep(0.01, 0.12, abs(across - 0.27));
	shine += 0.5 * (1.0 - smoothstep(0.0, 0.043, abs(across - 0.43)));
	float glancing = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 2.0);
	float dust = (1.0 - smoothstep(0.035, 0.107, rim)) * (0.21 + 0.45 * grain(floor(UV * 375.0)));
	NORMAL = normalize(NORMAL + 0.032 * (TANGENT * bends.x + BINORMAL * bends.y));
	ROUGHNESS = 0.31 + 0.4 * dust;
	SPECULAR = 0.52;
	ALBEDO = vec3(0.014, 0.018, 0.022) + vec3(0.24, 0.17, 0.1) * dust;
	EMISSION = outside * vec3(0.94, 0.99, 0.985) * (1.0 - 0.33 * dust - 0.26 * glancing - 0.13 * lip - 0.18 * spot)
			+ glancing * vec3(0.21, 0.24, 0.28) + shine * vec3(0.06, 0.053, 0.044)
			+ vec3(0.13, 0.13, 0.11) * spot * (0.55 - 10.0 * rel.y) + vec3(0.008, 0.014, 0.014) * lip;
}
