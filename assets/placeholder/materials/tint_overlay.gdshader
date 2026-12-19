// Multiplies whatever is already drawn on a mesh by a colour: darkens or tints a generated
// model whose own textures are too light for its room. Used as a material_overlay by PropTint.
shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never, cull_back;

uniform vec4 tint : source_color = vec4(0.7, 0.6, 0.5, 1.0);


void fragment() {
	ALBEDO = tint.rgb;
}
