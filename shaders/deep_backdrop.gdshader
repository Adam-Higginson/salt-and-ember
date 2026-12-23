// The deep water behind everything: a shell round the camera painted by the
// same sums that things fade into (deep_sea.gdshaderinc).
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

#include "res://shaders/deep_sea.gdshaderinc"

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = deep_water(normalize(at - CAMERA_POSITION_WORLD), CAMERA_POSITION_WORLD);
}
