shader_type spatial;
render_mode cull_disabled, specular_disabled;
varying float tip;
void vertex() {
	tip = clamp(VERTEX.y, 0., 1.);
	vec3 p = MODEL_MATRIX[3].xyz;
	float wind = sin(TIME * 1.7 - p.x * .95 + p.z * .73);
	VERTEX.x += (.24 + .21 * wind) * tip * tip;
	NORMAL = vec3(0.,1.,0.);
}
void fragment() {
	ALBEDO = COLOR.rgb * (.36 + .85 * tip);
	EMISSION = ALBEDO * (.13 + .26 * tip);
}
