shader_type spatial;
render_mode cull_disabled;
// Pale sky reflected in cold glass, no flame behind the pane.
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float sky = smoothstep(-0.35, 0.55, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = mix(vec3(0.066,0.15,0.16),vec3(0.52,0.77,0.82),sky) + rim * 0.3;
	float band = 1.0 - smoothstep(0.06,0.28,abs(dot(NORMAL,vec3(0.27,0.9,0.0))-0.28));
	ALBEDO = mix(ALBEDO,vec3(0.75,0.89,0.92),0.62*band);
	ROUGHNESS = 0.21;
	SPECULAR = 0.8;
	ALPHA = 0.72 + rim * 0.18 + band * 0.1;
}
