shader_type spatial;
// A slant of light in the air: faint at its edges and where it meets the floor.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.71, 0.27);
uniform float strength = 0.2;

void fragment() {
	float middle = pow(abs(dot(NORMAL, VIEW)), 2.5);
	// 0 at the stone, 1 at the floor.
	float along = clamp(UV.y * 2.0, 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = strength * middle * smoothstep(0.0, 0.12, along) * (1.0 - smoothstep(0.55, 1.0, along));
}
