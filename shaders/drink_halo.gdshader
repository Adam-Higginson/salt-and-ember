shader_type spatial;
// Soft lantern light in the air (#950): round the neck of an open flask, and behind
// somebody as the drink warms them. Ragged like a wash of paint, not a lens flare.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled,
		fog_disabled;

uniform vec3 gold : source_color = vec3(1.0, 0.68, 0.2);
uniform vec3 ember : source_color = vec3(1.0, 0.54, 0.18);
uniform float strength = 0.0;
uniform float cover : hint_range(0.0, 1.0) = 0.4;
uniform float light = 0.3;
uniform float ragged : hint_range(0.0, 1.0) = 0.5;
// Nothing below this, in metres: it thins out before it meets the ground.
uniform float floor_height = -10000.0;

// How far it stands back from whoever looks, in metres, so it is behind the body from any side.
uniform float behind = 0.0;

varying float height;

#include "res://shaders/drink_noise.gdshaderinc"

void vertex() {
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	facing[3].xyz += normalize(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD) * behind;
	VERTEX.xy *= vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	height = (facing * vec4(VERTEX, 1.0)).y;
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float out_from = length(at);
	float brush = noise_flat(at * 2.6 - vec2(0.0, -TIME * 0.8)) * 0.65
			+ noise_flat(at * 6.5 - vec2(3.0, -TIME * 1.3)) * 0.35;
	float reach = 1.0 - (1.0 - brush) * 0.42 * ragged;
	float wash = 1.0 - smoothstep(0.0, reach, out_from);
	wash = wash * wash * mix(1.0, 0.55 + 0.9 * brush, ragged) * strength;
	wash *= smoothstep(floor_height, floor_height + 0.35, height);
	ALPHA = wash * cover;
	ALBEDO = mix(ember, gold, smoothstep(0.1, 0.7, wash)) * (ALPHA + wash * light);
}
