shader_type spatial;
// Painted curls of steam and warm light (#950), one brushed ribbon each. The mesh
// holds the line down the middle (its way along is the normal); the ribbon is
// opened out here to face whoever looks. UV is along and across, UV2 its own
// number and half its width.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled,
		fog_disabled, skip_vertex_transform;

uniform vec3 inner : source_color = vec3(1.0, 0.87, 0.58);
uniform vec3 outer : source_color = vec3(1.0, 0.58, 0.2);
// How far along the brush has got, and how much of the stroke is still wet behind it.
uniform float head = 1.0;
uniform float tail = 1.0;
uniform float strength = 1.0;
uniform float cover : hint_range(0.0, 1.0) = 0.6;
uniform float light = 0.3;
// How far it wavers, in metres, more towards the end.
uniform float sway = 0.03;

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
	at += across * (UV.y * 2.0 - 1.0) * UV2.y * length(MODEL_MATRIX[0].xyz);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float across = UV.y * 2.0 - 1.0;
	float bristle = noise_flat(vec2(UV.x * 7.0 - TIME * 0.9 + own * 7.0, across * 3.5 + own * 3.0));
	float swell = noise_flat(vec2(UV.x * 8.0 - TIME * 1.3 + own * 5.0, own));
	float wet = smoothstep(head, head - 0.16, UV.x) * smoothstep(head - tail, head - tail * 0.35, UV.x);
	wet *= smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float full = wet * (0.45 + 0.6 * swell);
	float bend = across + (swell - 0.5) * 0.9;
	float edge = full - abs(bend) - (bristle - 0.35) * 0.7;
	float stroke = smoothstep(0.0, 0.34, edge) * smoothstep(0.0, 0.25, wet);
	float core = smoothstep(0.2, 0.7, edge);
	float shown = stroke * strength * (0.6 + 0.4 * core);
	ALPHA = shown * cover;
	ALBEDO = mix(outer, inner, core) * (ALPHA + shown * light);
}
