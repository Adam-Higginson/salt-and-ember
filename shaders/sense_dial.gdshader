shader_type spatial;
// The brass glass over a creature's head (#873): a picture of what it's up to,
// in a ring of light that fills or runs down. The same glass as the noise meter.
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D glass : source_color, filter_linear_mipmap;
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
// Beyond this many metres it stops shrinking, so it can be read across a beach.
uniform float full_size_to = 9.0;
uniform float biggest = 2.4;

// The groove the light runs in, as shares of the glass's half width.
const float GROOVE = 0.777;
const float GROOVE_HALF = 0.052;

void vertex() {
	float far = -(VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z;
	float grow = clamp(far / full_size_to, 1.0, biggest) * length(MODEL_MATRIX[0].xyz);
	VERTEX *= grow;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float out_from = length(at);
	float soft = fwidth(out_from);
	vec4 base = texture(glass, UV);
	float in_groove = 1.0 - smoothstep(GROOVE_HALF - soft, GROOVE_HALF + soft, abs(out_from - GROOVE));
	// Runs down clockwise from the top.
	float round_it = fract(atan(at.x, -at.y) / TAU + 1.0);
	float lit = in_groove * step(1.0 - fill, round_it) * step(0.001, fill);
	float core = 1.0 - smoothstep(0.0, GROOVE_HALF, abs(out_from - GROOVE));
	vec3 light = mix(tint.rgb, vec3(1.0, 0.95, 0.8), core * 0.55);
	vec3 colour = mix(base.rgb, light, lit);
	// The light catches the brass beside it.
	float near = 1.0 - smoothstep(0.0, 0.2, abs(out_from - GROOVE));
	colour += tint.rgb * near * (1.0 - in_groove) * 0.25 * step(1.0 - fill, round_it) * step(0.001, fill);
	// An ember where it's burning down.
	float turn = TAU * (1.0 - fill);
	vec2 tip = vec2(sin(turn), -cos(turn)) * GROOVE;
	float ember = step(0.001, fill) * step(fill, 0.995);
	float gap = length(at - tip);
	colour = mix(colour, tint.rgb, (1.0 - smoothstep(0.05, 0.17, gap)) * 0.7 * ember);
	colour = mix(colour, vec3(1.0, 0.97, 0.85), (1.0 - smoothstep(0.05, 0.08, gap)) * ember);
	vec4 drawn = texture(picture, clamp((UV - 0.5) / 0.5 + 0.5, 0.0, 1.0));
	vec2 inside = step(abs(UV - 0.5), vec2(0.25));
	colour = mix(colour, drawn.rgb, drawn.a * inside.x * inside.y);
	ALBEDO = colour;
	ALPHA = base.a;
}
