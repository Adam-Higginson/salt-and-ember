// The murk round a light in the deep: a soft ball that turns to face you.
// INSTANCE_CUSTOM is its colour, and how strong it is.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/deep_sea.gdshaderinc"

varying vec3 home;
varying flat vec4 light;

void vertex() {
	home = MODEL_MATRIX[3].xyz;
	light = INSTANCE_CUSTOM;
	vec3 way = normalize(CAMERA_POSITION_WORLD - home);
	float size = length(MODEL_MATRIX[0].xyz);
	// A little nearer than the thing it's round, or that would cut it in half.
	vec4 middle = VIEW_MATRIX * vec4(home + way * size * 0.18, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * size, 0.0, 0.0));
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float ball = (exp(-r * r * 4.0) - 0.018) * 0.6 + exp(-r * r * 22.0) * 0.6;
	float breath = 0.86 + 0.14 * sin(TIME * 0.8 + home.x * 3.0 + home.z);
	float far = distance(home, CAMERA_POSITION_WORLD);
	ALBEDO = light.rgb * light.a * max(ball, 0.0) * breath * smoothstep(1.0, 0.8, r)
			* glow_through(far) * smoothstep(0.6, 2.4, far);
}
