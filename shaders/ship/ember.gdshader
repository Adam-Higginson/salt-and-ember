// One spark: a short hot dash along the way it flies (its Y axis, which the
// particles' transform_align sets), turned to face you. It cools as it dies.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
	vec3 along = normalize(MODEL_MATRIX[1].xyz);
	vec3 side = normalize(cross(along, to_eye) + vec3(0.0001));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * size * 0.75, 0.0), vec4(along * size * 2.6, 0.0),
			vec4(to_eye * size, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float from = length(UV - 0.5) * 2.0;
	ALBEDO = COLOR.rgb * (smoothstep(0.5, 0.2, from) * 1.9 + pow(max(1.0 - from, 0.0), 2.0) * 0.8);
	ALPHA = COLOR.a * step(from, 1.0);
}
