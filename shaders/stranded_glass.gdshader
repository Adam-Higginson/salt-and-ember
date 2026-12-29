shader_type spatial;
render_mode cull_disabled;
// Pale sky reflected in cold glass, no flame behind the pane.
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float sky = smoothstep(-0.35, 0.55, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = mix(vec3(0.066,0.15,0.16),vec3(0.52,0.77,0.82),sky) + rim * 0.3;
	ROUGHNESS = 0.15;
	SPECULAR = 0.8;
	ALPHA = 0.57 + rim * 0.4;
}
