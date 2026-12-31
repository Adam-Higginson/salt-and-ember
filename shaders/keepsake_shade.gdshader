shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

void fragment() {
	ALBEDO = vec3(0.043, 0.009, 0.003);
	ALPHA = 0.82 * (1.0 - smoothstep(0.13, 0.5, length(UV - 0.5)));
}
