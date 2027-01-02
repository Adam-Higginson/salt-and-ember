shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
varying vec3 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 flow = vec2(point.z + point.x, point.y - TIME * 1.3);
	float cloud = texture(wash, flow * 0.068).r;
	float fringe = texture(wash, flow * 0.28 + 0.12 * cloud - vec2(0.0, TIME * 0.07)).r;
	float spray = 0.65 * cloud + 0.35 * fringe;
	float distance_to_jet = length((UV - vec2(0.5, 0.57)) * 2.2);
	float edge = 1.0 - smoothstep(0.1, 1.0, distance_to_jet);
	ALBEDO = mix(vec3(0.09, 0.32, 0.48), vec3(0.7, 0.91, 0.96), spray);
	ALPHA = edge * smoothstep(0.28, 0.72, spray) * 0.95;
}
