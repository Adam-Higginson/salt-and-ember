// The great lantern's light hanging in the fog about it (great_lantern_relit.gd).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled,
		fog_disabled, skip_vertex_transform;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 colour : source_color = vec4(1.0, 0.56, 0.26, 1.0);
// How strongly the light breaks into beams between the lantern's bars.
uniform float beams : hint_range(0.0, 2.0) = 1.0;
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	VERTEX = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz + vec3(VERTEX.xy * size, 0.0);
}

void fragment() {
	float from = length(UV - 0.5) * 2.0;
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	// Only the fog between you and what stands there can glow.
	float room = clamp((VERTEX.z - behind.z / behind.w) / 30.0 + 0.4, 0.0, 1.0);
	float glow = pow(max(1.0 - from, 0.0), 2.4) * 0.5 + pow(max(1.0 - from * 2.6, 0.0), 2.0) * 0.35;
	vec2 out_ = UV - 0.5;
	float turn = atan(out_.y, out_.x);
	// Two fans of beams turning slowly through each other. Whole numbers of beams,
	// so there is no seam where the angle starts again.
	float fan = 0.5 + 0.5 * sin(turn * 9.0 + TIME * 0.13);
	float other = 0.5 + 0.5 * sin(turn * 14.0 - TIME * 0.09 + 2.0);
	float beam = pow(fan, 2.5) * (0.35 + 0.65 * other) + pow(other, 6.0) * 0.4;
	beam *= smoothstep(0.1, -0.06, out_.y);  // up and out, never down over the sea
	glow += beam * beams * pow(max(1.0 - from, 0.0), 1.7) * smoothstep(0.03, 0.2, from) * 0.42;
	glow *= mix(1.0, 0.35, smoothstep(0.0, 0.22, out_.y));  // the sea drinks it
	ALBEDO = colour.rgb;
	ALPHA = glow * room * strength * smoothstep(3.0, 16.0, -VERTEX.z);
}
