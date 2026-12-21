shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

void vertex() {
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.)).xyz;
	VERTEX = at + VERTEX * length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(1.);
}

void fragment() {
	float body = 1. - smoothstep(.04, .49, length(UV - .5));
	ALBEDO = vec3(1., .52, .16);
	ALPHA = body * COLOR.a * .64;
}
