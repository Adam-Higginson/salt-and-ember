shader_type spatial;
render_mode unshaded, depth_draw_never;

// Keep the centre dark. A little light escapes past one side of the shadow.
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float shadow = 0.72 * (1.0 - smoothstep(0.0, 0.82, length(p)));
	float drift = 0.7 * TIME + MODEL_MATRIX[3].x * 3.0;
	vec2 pool = p - vec2(0.18 + 0.045 * sin(drift), 0.04);
	float radius = length(pool * vec2(1.14, 1.34));
	float scatter = sin(pool.y * 11.0 + pool.x * 4.0 + drift);
	float caustic = (1.0 - smoothstep(0.0, 0.34, abs(radius - 0.40 + 0.06 * scatter)))
			* smoothstep(-0.08, 0.40, pool.x + pool.y * 0.52) * (0.67 + 0.33 * scatter);
	float light = (1.0 - smoothstep(0.0, 0.83, radius)) * 0.09 + caustic * 0.15;
	ALBEDO = mix(vec3(0.009,0.017,0.019), vec3(0.16,1.16,0.63), light);
	ALPHA = max(shadow, light);
}
