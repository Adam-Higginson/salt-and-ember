shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float phase = 0.0;
uniform float dispersal = 0.0;
uniform float drained = 0.0;
uniform bool fringe = false;
uniform bool drifting = false;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;

void vertex() {
	// Centre each plume on its joint, even when the camera circles it.
	mat4 mv = MODELVIEW_MATRIX;
	mv[0].xyz = vec3(length(mv[0].xyz), 0., 0.);
	mv[1].xyz = vec3(0., length(mv[1].xyz), 0.);
	mv[2].xyz = vec3(0., 0., 1.);
	MODELVIEW_MATRIX = mv;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.x += 0.15 * sin(4.0 * p.y + TIME * 1.43 + phase * 7.0);
	float t = TIME * 0.24 + phase;
	float radius = length(p);
	float angle = (0.84 + 0.55 * sin(phase * 7.)) * radius + 0.59 * sin(t * 1.7 + p.x * 3.0);
	vec2 q = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p;
	vec2 flow = q * 0.33 + vec2(phase, t * 0.27);
	vec2 curl = vec2(texture(field, flow).r, texture(field, flow + 0.37).r) - 0.5;
	vec2 warped = flow + curl * 0.17;
	float wave = texture(field, warped * 1.23 - vec2(t * 0.13, 0.0)).r;
	float brush = texture(field, warped * vec2(2.2, 4.0)).r;
	float body = 1.0 - radius + 0.3 * (wave - 0.5) + 0.82 * curl.x;
	float rim = 1.0 - smoothstep(0.06, 0.55, body);
	float edge = smoothstep(0.46, 0.78, wave * 0.84 + brush * 0.16);
	vec3 ink = mix(vec3(0.002, 0.003, 0.014), vec3(0.019, 0.032, 0.089), edge);
	ALBEDO = ink + vec3(0.13, 0.18, 0.29) * rim * (0.09 + 0.34 * edge);
	float opacity = smoothstep(0.005, 0.31, body) * (1.0 - smoothstep(0.74, 1.0, length(UV * 2.0 - 1.0)));
	if (fringe) {
		ALBEDO += vec3(0.06, 0.095, 0.18) * (1.0 - UV.y);
		opacity *= 0.65 * smoothstep(0.04, 0.78, UV.y);
	}
	ALBEDO = mix(ALBEDO, dot(ALBEDO, vec3(0.3, 0.45, 0.25)) * vec3(0.42, 0.44, 0.66), drained);
	ALPHA = opacity * (drifting ? COLOR.a * 0.28 : 0.985) * (1.0 - dispersal);
}
