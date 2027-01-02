// The Imperial Watch's flag. It streams downwind from its pole (local X and Z nought) with the
// island's own wind, droops when that drops, and ripples run out along it to the torn fly.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float length_m = 2.8;
// How far the wind is turned by the time it is round the roof, in radians. Straight down the
// island's own wind the flag would be edge-on to the path, and nobody could read it.
uniform float turned = -0.7;
// How far it has been taken in, 0 flying to 1 gathered at the pole.
uniform float gathered : hint_range(0.0, 1.0) = 0.0;
varying float fold;

// How far the cloth is out of its plane, [u] of the way along.
float ripple(float u, float y, float blow) {
	float t = TIME * (3.2 + 2.0 * blow);
	return u * (0.12 * sin(u * 4.5 - t + y * 0.9) + 0.03 * sin(u * 11.0 - t * 1.7 - y * 2.1));
}

void vertex() {
	float u = clamp(VERTEX.x / length_m, 0.0, 1.0);
	float blow = clamp(wind_strength * (0.55 + 0.45 * wind_gust), 0.0, 1.3);
	vec2 blowing = mat2(vec2(cos(turned), sin(turned)), vec2(-sin(turned), cos(turned))) * wind_direction;
	vec3 down = normalize(vec3(blowing.x, 0.0, blowing.y));
	vec3 along = normalize((inverse(MODEL_MATRIX) * vec4(down, 0.0)).xyz);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), along));
	float droop = mix(mix(0.95, 0.1, smoothstep(0.1, 0.75, blow)), 1.5, gathered);
	float y = VERTEX.y;
	float off = ripple(u, y, blow) * mix(0.5, 1.0, blow);
	float slope = (ripple(u + 0.02, y, blow) - ripple(u - 0.02, y, blow)) / (0.04 * length_m);
	fold = off;
	float out_by = VERTEX.x * cos(droop * u) * (1.0 - 0.07 * blow) * (1.0 - 0.9 * gathered);
	off *= 1.0 - 0.8 * gathered;
	VERTEX = along * out_by + side * off + vec3(0.0, y - VERTEX.x * sin(droop * u) * (1.0 - 0.6 * gathered)
			+ 0.03 * u * sin(TIME * 4.0 - u * 5.0), 0.0);
	NORMAL = normalize(side - along * slope);
}

void fragment() {
	vec4 paint = texture(cloth, UV);
	ALPHA = paint.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = paint.rgb * (1.0 + 1.1 * fold);
	// The sky comes through thin cloth.
	BACKLIGHT = paint.rgb * 0.35;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
