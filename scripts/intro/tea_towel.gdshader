shader_type spatial;
render_mode cull_disabled;

void fragment() {
	vec2 edge = min(UV, 1.0 - UV);
	float thread = sin(UV.x * 680.0) * sin(UV.y * 1720.0);
	float weave = 1.0 - smoothstep(0.001, 0.004, fwidth(UV.x));
	float stripe = max(1.0 - smoothstep(0.023, 0.027, abs(edge.x - 0.112)),
		1.0 - smoothstep(0.008, 0.012, abs(edge.x - 0.17)));
	float hem = 1.0 - smoothstep(0.002, 0.005, abs(edge.y - 0.025));
	vec3 linen = mix(vec3(0.76, 0.62, 0.44), vec3(0.35, 0.055, 0.037), max(stripe, hem));
	ALBEDO = linen * (0.96 + thread * 0.2 * weave + 0.035 * sin(UV.x * 105.0));
	ROUGHNESS = 0.96;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
