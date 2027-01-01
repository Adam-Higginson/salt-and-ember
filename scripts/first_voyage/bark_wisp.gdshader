shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform float age;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float h = 1.0 - UV.y;
	float wave = 10.0 * h - TIME * 2.1;
	float curl = sin(wave) + 0.45 * sin(wave * 1.7 + 0.7);
	float x = UV.x - 0.5 - h * (0.21 * curl + 0.05);
	float r = abs(x) / (0.021 + h * 0.135);
	ALBEDO = mix(vec3(0.023,0.018,0.034), vec3(0.17,0.18,0.22), h);
	ALPHA = (0.52 * exp(-r*r) + 0.25 * exp(-0.25*r*r))
		* smoothstep(0.0,0.05,h) * (1.0 - smoothstep(0.25,0.96,h))
		* (1.0 - smoothstep(0.55,0.82,age));
}
