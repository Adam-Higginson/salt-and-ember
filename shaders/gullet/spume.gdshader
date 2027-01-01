shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
// One puff of spray or mist, for particles. COLOR is its own.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// 0 when the lights are out: it must not shine by itself.
uniform float lights : hint_range(0.0, 1.0) = 1.0;
uniform float torn : hint_range(0.0, 1.0) = 0.5;
// Each card thins out just above the water. Cut off by it, a row of them makes steps.
uniform float water_level = -1000.0;
varying float seed;
varying float high;

void vertex() {
	seed = fract(INSTANCE_CUSTOM.w * 7.31 + float(INSTANCE_ID) * 0.137);
	mat4 face = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float turn = seed * 6.28 + INSTANCE_CUSTOM.x;
	face = face * mat4(vec4(cos(turn), -sin(turn), 0, 0), vec4(sin(turn), cos(turn), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
	float big = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * face * mat4(vec4(big, 0, 0, 0), vec4(0, big, 0, 0), vec4(0, 0, big, 0), vec4(0, 0, 0, 1));
	high = (INV_VIEW_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float n = texture(grain, UV * 0.55 + seed).r * 0.65 + texture(grain, UV * 1.9 - seed).r * 0.35;
	// Never a round ball: each is pulled out of shape its own way.
	at += (vec2(texture(grain, UV * 0.3 + seed * 5.0).r, texture(grain, UV * 0.3 - seed * 3.0).r) - 0.5) * 1.3;
	float body = smoothstep(0.95, 0.0, length(at * vec2(1.0, 1.0 + seed * 0.7)) + (n - 0.5) * 1.1 * max(torn, 0.5)) * smoothstep(1.0, 0.7, length(UV * 2.0 - 1.0));
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float soft = clamp((VERTEX.z - behind.z / behind.w) * 0.8, 0.0, 1.0);
	float near = smoothstep(0.8, 3.0, -VERTEX.z);
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.3 * lights;
	ALPHA = body * COLOR.a * soft * near * smoothstep(0.0, 0.9, high - water_level) * mix(1.0, smoothstep(0.34, 0.74, n + texture(grain, UV * 4.3 + seed * 3.0).r * 0.3 - 0.15), torn);
}
