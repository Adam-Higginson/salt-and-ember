shader_type spatial;
// One ember rising off somebody warmed through (#950): a bright heart in a gold dab,
// with a burnt edge that shows on pale sand as well as in the dark.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled,
		fog_disabled;

uniform float strength = 1.0;

void vertex() {
	// Each one leans its own way.
	float lean = float(INSTANCE_ID) * 2.4;
	VERTEX.xy = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * VERTEX.xy;
	// A few big ones among sparks.
	float size = length(MODEL_MATRIX[0].xyz) * (INSTANCE_ID % 4 == 0 ? 1.3 : 0.55);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= size;
}

void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * vec2(1.0, 1.35);
	at.x += at.y * at.y * 0.35;
	float out_from = length(at);
	float core = 1.0 - smoothstep(0.1, 0.27, out_from);
	float dab = 1.0 - smoothstep(0.32, 0.46, out_from);
	float halo = pow(max(1.0 - out_from, 0.0), 2.0);
	vec3 paint = mix(vec3(0.95, 0.2, 0.02), vec3(1.0, 0.55, 0.09), smoothstep(0.46, 0.25, out_from));
	paint = mix(paint, vec3(1.0, 0.9, 0.58), core);
	float shown = COLOR.a * strength;
	ALPHA = dab * shown;
	ALBEDO = (paint * dab * (1.0 + core * 1.1) + vec3(1.0, 0.4, 0.08) * halo * 0.22) * shown;
}
