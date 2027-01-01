shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_disabled;
// Water pouring off its back. u is across a sheet and v is metres down it.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
// 0 dry, 1 pouring: how much is still up there to come down.
uniform float lights : hint_range(0.0, 1.0) = 1.0;
uniform float flow : hint_range(0.0, 1.0) = 0.0;
varying float steep;

void vertex() {
	steep = 1.0 - abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
}

void fragment() {
	float t = TIME;
	// The model file counts v from the other end.
	float down = 1.0 - UV.y;
	float rope = texture(grain, vec2(UV.x * 0.55, down * 0.05 - t * 0.2)).r;
	float fine = texture(grain, vec2(UV.x * 1.5 + rope * 0.5, down * 0.13 - t * 0.5)).r;
	// It comes over the edge unevenly, here and there, and not all in a row.
	float lip = texture(grain, vec2(UV.x * 0.6 + 0.13, 0.7)).r;
	float side = smoothstep(0.0, 0.22 + rope * 0.12, UV.x) * smoothstep(1.0, 0.78 - rope * 0.12, UV.x);
	float sheet = smoothstep(0.8 - flow * 0.5, 1.0 - flow * 0.35, rope * 0.62 + fine * 0.5 + side * 0.18);
	float white = smoothstep(0.5, 0.85, fine * 0.7 + rope * 0.45);
	ALBEDO = mix(vec3(0.1, 0.27, 0.34), vec3(0.66, 0.83, 0.88), white);
	EMISSION = vec3(0.1, 0.24, 0.29) * (0.35 + white) * 0.8 * lights;
	ROUGHNESS = 0.3;
	ALPHA = clamp(sheet * side * (0.45 + 0.5 * white) * smoothstep(0.0, 0.1, flow) * smoothstep(0.3 + lip * 2.4, 2.0 + lip * 3.2, down), 0.0, 0.92);
}
