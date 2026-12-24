shader_type spatial;
// Chimney smoke, painted: each puff is a soft, ragged brush dab turned to the
// camera. Neighbours overlap into one plume, and each one breaks up as it ages,
// so the plume thins out instead of ending in round dots.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Soft blotches, tiling both ways.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
// How much the side towards the sky is lifted over the underside.
uniform float sky_light : hint_range(0.0, 0.5) = 0.14;

// How far through its life this puff is, 0 to 1, and a number all its own.
varying float age;
varying float own;


void vertex() {
	age = INSTANCE_CUSTOM.y;
	own = fract(float(INSTANCE_ID) * 0.6180339);
	float turn = INSTANCE_CUSTOM.x + own * TAU;
	mat4 facing = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	mat4 spun = mat4(vec4(cos(turn), -sin(turn), 0.0, 0.0), vec4(sin(turn), cos(turn), 0.0, 0.0),
			vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing * spun
			* mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0),
					vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	// Which way is up on screen for this turned quad, for the sky's light.
	COLOR.rgb *= 1.0 + sky_light * dot(vec2(-sin(turn), cos(turn)), VERTEX.xy) * 2.0;
}


void fragment() {
	vec2 from_middle = UV - 0.5;
	// Two looks at the blotches, drifting apart, so the edge curls as it goes.
	float big = texture(brush, UV * 0.5 + vec2(own, own * 7.0) + age * vec2(0.06, -0.09)).r;
	float fine = texture(brush, UV * 0.95 + vec2(own * 3.0, own) - age * vec2(0.11, 0.05)).r;
	float ragged = length(from_middle) * 2.0 + (big - 0.5) * 0.9 + (fine - 0.5) * 0.35;
	float shape = 1.0 - smoothstep(0.25, 1.0, ragged);
	// Holes open in it as it ages.
	shape *= smoothstep(age * 0.55 - 0.1, age * 0.55 + 0.3, big * 0.6 + fine * 0.4);
	// Nothing reaches the quad's own edge, however ragged.
	shape *= 1.0 - smoothstep(0.36, 0.5, length(from_middle));
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * shape;
}
