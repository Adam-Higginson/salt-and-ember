shader_type spatial;
// The soft puff of steam off an open flask (#950), one brushed ribbon a strand. The
// mesh holds the line down the middle (its way along is the normal); the ribbon is
// opened out here to face whoever looks. UV is along and across, UV2 its own number
// and half its width.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled,
		fog_disabled, skip_vertex_transform;

uniform vec3 inner : source_color = vec3(1.0, 0.83, 0.6);
uniform vec3 outer : source_color = vec3(1.0, 0.73, 0.46);
// How far up it has got.
uniform float head = 1.0;
uniform float strength = 1.0;
uniform float cover : hint_range(0.0, 1.0) = 0.28;
uniform float light = 0.06;
// How far it wavers, in metres, more towards the end.
uniform float sway = 0.035;
// How much wider than drawn.
uniform float plump = 1.0;

varying flat float own;

#include "res://shaders/drink_noise.gdshaderinc"

void vertex() {
	own = UV2.x;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float waver = UV.x * 7.0 - TIME * 3.4 + own * 2.3;
	at += vec3(sin(waver), 0.6 * sin(waver * 1.7), cos(waver * 0.8 + own)) * sway * UV.x;
	vec3 way = mat3(MODEL_MATRIX) * NORMAL;
	vec3 across = cross(way, CAMERA_POSITION_WORLD - at);
	across /= max(length(across), 0.0001);
	at += across * (UV.y * 2.0 - 1.0) * UV2.y * plump * length(MODEL_MATRIX[0].xyz);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float across = UV.y * 2.0 - 1.0;
	float brush = noise_flat(vec2(UV.x * 5.0 - TIME * 1.1 + own * 7.0, across * 1.6 + own * 3.0));
	// It thins away at both ends rather than narrowing to a point.
	float wet = smoothstep(head, head - 0.45, UV.x) * smoothstep(0.0, 0.12, UV.x)
			* smoothstep(1.0, 0.35, UV.x);
	float body = 1.0 - smoothstep(0.0, 1.0, abs(across) + (brush - 0.4) * 0.5);
	float shown = body * wet * (0.55 + 0.6 * brush) * strength;
	ALPHA = shown * cover;
	ALBEDO = mix(outer, inner, body) * (ALPHA + shown * light);
}
