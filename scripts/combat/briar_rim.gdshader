shader_type spatial;
// A cold edge round the briarthorn by night, warming as it gets angry, so it stands off the dark.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec3 colour : source_color = vec3(0.49, 1.0, 0.78);
uniform float strength = 0.35;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = colour * edge * strength;
}
