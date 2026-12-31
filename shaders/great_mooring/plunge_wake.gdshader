shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D wash : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p * vec2(2.0, 2.6));
	float eddy = texture(wash, p * 1.3 + vec2(TIME * 0.06, 0.0)).r;
	float wave = r + (eddy - 0.5) * 0.21;
	float fringe = texture(wash, p * 1.7 + vec2(0.0, TIME * 0.18)).r;
	float broken = sin(wave * 36.0 - TIME * 6.0) * 0.09 + fringe * 0.49 + eddy * 0.38;
	ALBEDO = mix(vec3(0.07, 0.39, 0.44), vec3(0.5, 0.74, 0.76), broken);
	ALPHA = (1.0 - smoothstep(0.36, 0.92, wave)) * 0.8 * smoothstep(0.2, 0.62, broken - r * 0.27);
}
