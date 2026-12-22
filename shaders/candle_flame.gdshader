// One candle's flame (#834): a quad that turns to face the camera about its
// upright axis. A calm teardrop, blue at the wick, near white in the belly and
// amber at the edge, with its own soft halo. A draught leans it and cold turns
// it blue. The flame covers what is behind it, or a bright wall would wash it
// white; only its halo is added.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;

uniform float seed = 0.0;
// 1 burns well, 0 is out.
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float cold : hint_range(0.0, 1.0) = 0.0;
// How far the tip is blown sideways, in widths of the quad.
uniform float lean = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
}

void fragment() {
	float t = TIME + seed * 5.1;
	// The flame stands in the middle third of the quad, its foot at 0.2 up.
	float tall = 0.46 * mix(0.35, 1.0, strength) * (1.0 + 0.05 * sin(t * 7.1) * sin(t * 3.3));
	float up = (1.0 - UV.y - 0.2) / tall;
	float bend = lean + 0.035 * sin(t * 2.7) + 0.02 * sin(t * 6.3 + up * 2.0);
	float across = (UV.x - 0.5) - bend * up * up;
	// Full low down, drawn out to a point.
	float belly = 0.105 * sqrt(clamp(up * 3.2, 0.0, 1.0)) * pow(clamp(1.0 - up, 0.0, 1.0), 0.62);
	float inside = 1.0 - smoothstep(belly * 0.55, belly + 0.012, abs(across));
	inside *= step(0.0, up) * step(up, 1.0);
	float heart = 1.0 - smoothstep(0.0, belly * 0.8 + 0.001, abs(across));
	vec3 body = mix(vec3(1.0, 0.42, 0.07), vec3(1.0, 0.78, 0.36), heart);
	body = mix(vec3(0.12, 0.25, 0.9), body, smoothstep(0.02, 0.3, up));
	// The dark place round the wick.
	body *= mix(0.35, 1.0, smoothstep(0.0, 0.2, length(vec2(across * 6.0, up - 0.08))));
	body = mix(body, vec3(0.35, 0.6, 1.0) * (0.6 + heart), cold * 0.85);
	vec2 from = vec2(UV.x - 0.5 - bend * 0.2, (1.0 - UV.y) - 0.2 - tall * 0.42);
	float halo = pow(clamp(1.0 - length(from) * 2.1, 0.0, 1.0), 2.6);
	vec3 air = mix(vec3(1.0, 0.45, 0.12), vec3(0.25, 0.45, 1.0), cold) * halo * 0.16;
	float lit = smoothstep(0.0, 0.15, strength);
	ALBEDO = (body * inside * 1.05 + air) * lit;
	ALPHA = inside * 0.92 * lit;
}
