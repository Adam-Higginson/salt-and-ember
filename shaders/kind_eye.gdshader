shader_type spatial;
// A living eye (#1146), drawn from its angles so it stays sharp however close the
// camera comes: an iris with depth behind a clear front, the lid's shadow over it,
// and light caught where a window or a lamp would be, which stays put as she looks about.
render_mode cull_back;
#include "res://shaders/soft_paint.gdshaderinc"

uniform vec3 iris_dark : source_color = vec3(0.20, 0.095, 0.050);
uniform vec3 iris_warm : source_color = vec3(0.56, 0.32, 0.16);
uniform vec3 white_colour : source_color = vec3(0.87, 0.79, 0.70);
uniform float iris_size = 34.0;
uniform float pupil_size = 15.0;
uniform float catchlight : hint_range(0.0, 2.0) = 0.75;

void fragment() {
	// Degrees from the middle of the iris.
	vec2 at = (UV - 0.5) * vec2(180.0, -180.0);
	float r = length(at);
	vec3 seen = normalize(VIEW);
	// The iris lies behind the clear front, so it shifts a little as you move.
	vec3 across = normalize(TANGENT);
	vec2 slip = vec2(dot(seen, normalize(vec3(1.0, 0.0, 0.0))), dot(seen, vec3(0.0, 1.0, 0.0)))
			- vec2(NORMAL.x, NORMAL.y);
	vec2 deep = at - slip * 6.0 * smoothstep(iris_size + 4.0, iris_size - 14.0, r);
	float rd = length(deep);
	float a = atan(deep.y, deep.x);
	float fibre = 0.5 + 0.28 * sin(a * 23.0 + 2.0 * sin(a * 5.0)) + 0.22 * sin(a * 41.0 + rd * 0.2);
	float glow = smoothstep(16.0, -26.0, deep.y);
	vec3 iris = mix(iris_dark, iris_warm, glow * (0.55 + 0.45 * fibre) * smoothstep(iris_size, iris_size * 0.55, rd));
	iris *= 0.82 + 0.30 * fibre;
	iris = mix(iris, iris_dark * 0.28, smoothstep(iris_size * 0.74, iris_size, rd));
	iris = mix(vec3(0.010, 0.006, 0.005), iris, smoothstep(pupil_size - 1.4, pupil_size + 1.6, rd));
	vec3 white = mix(white_colour, vec3(0.50, 0.27, 0.19), 0.75 * smoothstep(36.0, 66.0, abs(at.x)));
	vec3 paint = mix(iris, white, smoothstep(iris_size - 1.2, iris_size + 2.2, r));
	// The upper lid and its lashes shade the top of the eye.
	paint *= mix(0.30, 1.0, smoothstep(25.0, 5.0, at.y + 0.004 * at.x * at.x));
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_strength;
	AO_LIGHT_AFFECT = 0.0;
	// What the clear front reflects: a tall soft window up and to one side, and a
	// faint answer to it from below.
	vec3 back = reflect(-seen, normalize(NORMAL));
	vec2 pane = back.xy - vec2(-0.40, 0.50);
	float window = smoothstep(0.21, 0.10, length(pane * vec2(1.0, 0.82)));
	float answer = smoothstep(0.17, 0.02, length(back.xy - vec2(0.42, -0.42)));
	EMISSION = vec3(1.0, 0.96, 0.90) * (window * 0.95 + answer * 0.09) * catchlight * smoothstep(60.0, 44.0, r);
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.45, 0.6, facing) * (LIGHT_IS_DIRECTIONAL ? smoothstep(0.1, 0.9, ATTENUATION) : 1.0);
	vec3 light = capped(LIGHT_COLOR) * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	DIFFUSE_LIGHT += light * paint_response(facing, lit);
	float gleam = max(0.0, dot(NORMAL, normalize(LIGHT + VIEW)));
	SPECULAR_LIGHT += light * lit * pow(gleam, 240.0) * 1.1;
}
