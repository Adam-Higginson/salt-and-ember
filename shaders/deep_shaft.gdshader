// One shaft of light let down through the waves, on an upright sheet that
// turns to face you: brushed streaks, brightest at the top, that open and
// close as the surface over them moves.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/deep_sea.gdshaderinc"

uniform float strength = 0.16;

varying vec3 home;

void vertex() {
	home = MODEL_MATRIX[3].xyz;
	vec3 out_way = CAMERA_POSITION_WORLD - home;
	out_way.y = 0.0;
	vec3 side = normalize(cross(MODEL_MATRIX[1].xyz, out_way + vec3(0.001, 0.0, 0.0)));
	vec3 at = home + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + MODEL_MATRIX[1].xyz * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float opening = smoothstep(0.30, 0.72, deep_noise(vec3(home.xz * 0.2, TIME * 0.17)));
	float streak = deep_noise(vec3(x * 5.0 + home.x, UV.y * 0.7, TIME * 0.22)) * 0.6
			+ deep_noise(vec3(x * 13.0 - home.z, UV.y * 0.5, TIME * 0.3)) * 0.4;
	float soft = pow(1.0 - x * x, 2.0);
	float fall = pow(1.0 - UV.y, 1.5) * smoothstep(0.0, 0.05, UV.y);
	float near = smoothstep(1.5, 7.0, distance(home.xz, CAMERA_POSITION_WORLD.xz));
	float far = exp(-distance(home, CAMERA_POSITION_WORLD) / 55.0);
	ALBEDO = (vec3(0.20, 0.62, 0.68) + vec3(0.4, 0.5, 0.8) * deep_flash * 3.0) * soft * fall * opening
			* smoothstep(0.34, 0.8, streak) * strength * near * far * (surface_glow + deep_flash * 3.0);
}
