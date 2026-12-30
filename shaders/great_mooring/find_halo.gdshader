shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The light behind a treasure held up, as in sparkle.gdshader, but with no mist on it: down
// here the air is thick, and it showed the whole square that the light is drawn on.

uniform vec4 colour : source_color = vec4(1.0, 0.86, 0.5, 1.0);
uniform float energy = 3.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float spot = 1.0 - smoothstep(0.0, 0.5, length(UV - 0.5));
	ALBEDO = colour.rgb * energy * spot * spot * COLOR.a;
}
