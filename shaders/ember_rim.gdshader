// A second pass on the existing skin. Never hide the underlying player.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform float strength = 1.0;

void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.42, 0.09);
	ALPHA = smoothstep(0.38, 0.9, rim) * strength;
}
