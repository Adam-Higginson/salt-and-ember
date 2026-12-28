// The fog that gathers at the end of the island's sea (#1143): soft pieces in rows along it, each
// turned to the eye. They creep in as the swimmer nears, and nobody sees them from the shore.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 colour : source_color = vec4(0.6, 0.55, 0.65, 1.0);
uniform sampler2D billows : filter_linear_mipmap, repeat_enable;
// How far out it creeps in from, in metres.
uniform float creeps = 16.0;

varying float seed;
varying float thick;
varying float far;

void vertex() {
	seed = INSTANCE_CUSTOM.r;
	thick = INSTANCE_CUSTOM.a;
	vec3 middle = MODEL_MATRIX[3].xyz;
	middle.xz += INSTANCE_CUSTOM.gb * creeps * (1.0 - amount);
	vec3 facing = CAMERA_POSITION_WORLD - middle;
	facing.y = 0.0;
	facing = normalize(facing + vec3(0.0, 0.0, 0.0001));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), facing));
	vec3 world = middle + side * VERTEX.x * length(MODEL_MATRIX[0].xyz)
			+ vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	far = distance(middle, CAMERA_POSITION_WORLD);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float lump = texture(billows, vec2(UV.x * 0.8 + seed * 7.0 + TIME * 0.008, UV.y * 0.45 + seed)).r;
	float wisp = texture(billows, vec2(UV.x * 1.9 - TIME * 0.013 + seed * 3.0, UV.y * 1.2 + TIME * 0.006)).r;
	float across = 1.0 - smoothstep(0.18, 0.5, abs(UV.x - 0.5) + (wisp - 0.5) * 0.16);
	float top = smoothstep(0.05, 0.75, UV.y + (lump - 0.5) * 0.6 + (wisp - 0.5) * 0.25);
	float foot = 1.0 - smoothstep(0.80, 0.98, UV.y + (wisp - 0.5) * 0.08);
	float body = across * top * foot * mix(0.65, 1.0, lump);
	// Never across the lens, and never from the far side of the island.
	float near = smoothstep(4.0, 16.0, far) * (1.0 - smoothstep(70.0, 125.0, far));
	ALBEDO = colour.rgb * mix(0.82, 1.12, lump) * mix(1.06, 0.9, UV.y);
	ALPHA = min(body * 1.7, 0.94) * near * thick * smoothstep(0.0, 0.8, amount);
}
