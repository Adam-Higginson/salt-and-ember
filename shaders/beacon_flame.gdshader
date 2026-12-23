shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never,
		cull_disabled, shadows_disabled, fog_disabled;

uniform float speed = 1.45;
uniform float seed = 0.0;
uniform float intensity = 1.65;
// Where the fire starts, as a share of its height: inside the bowl's rim, or
// its foot shows through the gap underneath.
uniform float base = 0.03;
uniform vec4 core : source_color = vec4(1.0, 0.96, 0.48, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.62, 0.035, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.27, 0.012, 1.0);

// Whole numbers in, so both sides of a tile's edge get exactly the same
// answer. The usual sin() hash rounds differently on each side, and the
// flame broke into square patches that popped from frame to frame (#865).
float fire_hash(vec2 p) {
	uvec2 v = uvec2(ivec2(p)) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	return float((v.x ^ (v.x >> 16u)) & 65535u) / 65535.0;
}

float fire_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(fire_hash(i), fire_hash(i + vec2(1.0, 0.0)), u.x),
		mix(fire_hash(i + vec2(0.0, 1.0)),
			fire_hash(i + vec2(1.0)), u.x), u.y);
}

float tongue(float x, float y, float centre, float radius,
		float height, float phase, float t) {
	float h = clamp(y / height, 0.0, 1.0);
	float bend = 0.13 * sin(7.0 * h - t * 2.3 + phase)
			+ 0.07 * sin(13.0 * h - t * 3.1 + phase);
	float axis = centre + bend * h + 0.055 * h;
	float width = radius * (1.0 - pow(h, 1.45))
			* (0.84 + 0.28 * sin(h * 5.0));
	return min(width - abs(x - axis), height - y);
}

void vertex() {
	vec3 up_axis = vec3(0.0, 1.0, 0.0);
	vec3 right_axis = normalize(cross(up_axis, INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right_axis, 0.0),
		vec4(up_axis, 0.0),
		vec4(cross(right_axis, up_axis), 0.0),
		MODEL_MATRIX[3]);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float t = TIME * speed + seed;
	vec2 p = vec2(x * 4.0, y * 5.5 - t);
	float n = fire_noise(p) - 0.5;
	float fine = fire_noise(p * 2.3) - 0.5;
	float warped = x + (0.15 * n + 0.065 * fine) * (0.3 + y);

	float field = tongue(warped, y, -0.04, 0.40,
			0.86 + 0.065 * sin(t * 1.7), 0.0, t);
	field = max(field, tongue(warped, y, -0.32, 0.23,
			0.57 + 0.08 * sin(t * 2.1), 2.4, t));
	field = max(field, tongue(warped, y, 0.31, 0.25,
			0.66 + 0.075 * sin(t * 1.9), 4.7, t));

	field += (0.075 * n + 0.045 * fine) * smoothstep(0.1, 0.7, y);

	float heat = 1.0 - 1.12 * y - 0.52 * abs(warped)
			+ 0.23 * n + 0.09 * fine;
	vec3 col = mix(edge.rgb, body.rgb, smoothstep(0.08, 0.52, heat));
	col = mix(col, core.rgb, smoothstep(0.52, 0.88, heat));

	ALBEDO = col * mix(1.0, intensity, smoothstep(0.2, 0.8, heat));
	ALPHA = smoothstep(-0.025, 0.035, field)
			* smoothstep(base, base + 0.02, y)
			* (1.0 - smoothstep(0.95, 0.995, y));
}
