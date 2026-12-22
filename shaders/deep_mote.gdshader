// The slow snow of the deep: specks that are pale and cold by themselves and
// turn gold near the lantern. Close to your eye they swell and soften, as
// things too near to focus on do.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/deep_sea.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.45, 0.78, 0.86);
uniform float brightness = 0.55;

varying vec3 home;
varying float blur;
varying float seed;

void vertex() {
	home = MODEL_MATRIX[3].xyz;
	seed = float(INSTANCE_ID);
	float far = distance(home, CAMERA_POSITION_WORLD);
	blur = 1.0 - smoothstep(0.7, 3.2, far);
	float size = length(MODEL_MATRIX[0].xyz) * (1.0 + blur * 4.0);
	vec4 middle = VIEW_MATRIX * vec4(home, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * size, 0.0, 0.0));
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float disc = mix(exp(-r * r * 5.0), smoothstep(1.0, 0.7, r) * 0.10, blur);
	float twinkle = 0.55 + 0.45 * sin(TIME * (0.6 + fract(seed * 0.37)) + seed * 2.4);
	float him = distance(home, spirit.xyz);
	vec3 c = tint * brightness * (0.35 + 0.65 * twinkle);
	c += spirit_colour * spirit.w * 3.2 / (1.0 + him * him * 0.8);
	float far = distance(home, CAMERA_POSITION_WORLD);
	ALBEDO = c * disc * smoothstep(1.0, 0.85, r) * exp(-far / 16.0) * smoothstep(0.8, 2.6, far);
}
