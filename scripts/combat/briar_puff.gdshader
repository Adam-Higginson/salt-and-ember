shader_type spatial;
// A painted puff of dust: round lobes with a lit side, worn away from its edge as it fades.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

// How deep it fades where it meets the ground and what's in it, in metres. 0 is a hard edge.
uniform float soft = 0.0;
uniform sampler2D depth_behind : hint_depth_texture, filter_nearest;

varying flat float own;

void vertex() {
	own = fract(sin(float(INSTANCE_ID) * 12.9 + 4.0) * 437.5);
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float size = length(MODEL_MATRIX[1].xyz);
	float a = MODEL_MATRIX[3].x * 7.0 + MODEL_MATRIX[3].z * 3.0;
	MODELVIEW_MATRIX = VIEW_MATRIX * facing * mat4(vec4(cos(a), sin(a), 0, 0) * size,
			vec4(-sin(a), cos(a), 0, 0) * size, vec4(0, 0, size, 0), vec4(0, 0, 0, 1));
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float round_ = length(p) + 0.09 * sin(atan(p.y, p.x) * floor(3.0 + own * 4.0) + own * 40.0)
			+ 0.07 * sin(p.x * (7.0 + own * 6.0) + p.y * 7.0 + own * 20.0);
	float worn = 1.0 - smoothstep(0.35 + COLOR.a * 0.35, 0.62 + COLOR.a * 0.35, round_);
	if (soft > 0.0) {
		vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0,
				texture(depth_behind, SCREEN_UV).r, 1.0);
		worn *= clamp((VERTEX.z - at.z / at.w) / soft, 0.0, 1.0);
	}
	ALBEDO = COLOR.rgb * 0.6 * mix(0.72, 1.2, smoothstep(0.7, -0.6, p.y + 0.2 * sin(p.x * 6.0)));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	ALPHA = worn * COLOR.a;
}
