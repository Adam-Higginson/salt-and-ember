// Fog that walks slowly round the lamps, in torn folds. The Grave's, stood up.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform vec3 mist : source_color = vec3(0.09, 0.08, 0.13);
uniform vec3 pale : source_color = vec3(0.2, 0.19, 0.28);
uniform float drift = 0.004;
uniform float thick : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	vec2 at = vec2(UV.x * 2.0 + TIME * drift, UV.y * 0.3);
	vec2 bend = vec2(texture(field, at * 0.5 + TIME * 0.003).r, texture(field, at + 0.4).r) - 0.5;
	float folds = texture(field, at + bend * 0.55).r * 0.88
			+ texture(field, at * 2.5 - bend * 0.8 + vec2(TIME * drift, 0.0)).r * 0.12;
	// A cylinder's side takes only the top half of its texture.
	float height = 1.0 - UV.y * 2.0;
	float body = smoothstep(0.38 + height * 0.3, 0.68 + height * 0.22, folds);
	ALBEDO = mix(mist, pale, smoothstep(0.45, 0.75, folds) * (1.0 - height));
	ALPHA = body * thick * smoothstep(1.0, 0.45, height) * smoothstep(0.0, 0.3, height);
}
