// Sand lifted off the bed (#1143): soft and see-through, so it carries its own light.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 lit = vec4(1.0);
uniform vec3 sand : source_color = vec3(0.86, 0.74, 0.55);
uniform sampler2D distances : hint_depth_texture, filter_linear, repeat_disable;
varying float age;
varying float seed;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud(vec2 at) {
	vec2 cell = floor(at);
	vec2 in_it = smoothstep(0.0, 1.0, fract(at));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), in_it.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), in_it.x), in_it.y);
}

void vertex() {
	age = INSTANCE_CUSTOM.y;
	seed = fract(sin(float(INSTANCE_ID) * 78.233) * 43758.5453);
	float size = length(MODEL_MATRIX[0].xyz) * (0.35 + 0.9 * sqrt(age));
	float turn = INSTANCE_CUSTOM.x;
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(at, 0.0);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float lumps = cloud(at * 1.8 + seed * 30.0) * 0.6 + cloud(at * 4.1 + seed * 70.0) * 0.4;
	float shape = smoothstep(0.15, 0.75, (1.0 - length(at)) * (0.55 + lumps));
	float behind = texture(distances, SCREEN_UV).r;
	vec4 hit = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, behind, 1.0);
	float room = clamp((VERTEX.z - hit.z / hit.w) / 0.35, 0.0, 1.0);
	ALBEDO = sand * lit.rgb * (0.85 + 0.35 * lumps);
	ALPHA = shape * room * smoothstep(0.0, 0.08, age) * pow(1.0 - age, 1.6) * 0.42;
}
