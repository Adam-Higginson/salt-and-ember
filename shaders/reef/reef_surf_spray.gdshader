// What a falling wave throws off (#1143), for ReefSurfSpray: a drop drawn out along its flight,
// or a puff of torn mist. Both are water, so both are half see-through and soft edged, never a
// hard white dot. The particles are turned along their flight (align y).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 lit : source_color = vec3(0.95, 0.96, 0.98);
uniform vec3 shade : source_color = vec3(0.5, 0.7, 0.78);
// 0 is a drop, 1 is a puff of mist.
uniform float mist = 0.0;
uniform float strength = 0.7;

varying float age;
varying float seed;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 in_it = smoothstep(0.0, 1.0, fract(at));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), in_it.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), in_it.x), in_it.y);
}

void vertex() {
	age = clamp(INSTANCE_CUSTOM.y / max(INSTANCE_CUSTOM.w, 0.01), 0.0, 1.0);
	seed = hash(vec2(float(INSTANCE_ID), 7.0));
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 centre = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	// The way it is going, as it lies on the screen.
	vec2 along = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xy;
	float flight = length(along) / max(size, 0.0001);
	along = flight > 0.05 ? normalize(along) : vec2(0.0, 1.0);
	vec2 across = vec2(along.y, -along.x);
	vec2 wide;
	if (mist > 0.5) {
		// Torn open as it drifts.
		wide = vec2(1.5, 0.7) * size * mix(0.55, 1.5, sqrt(age));
		along = vec2(0.0, 1.0);
		across = vec2(1.0, 0.0);
		float turn = (seed - 0.5) * 0.5;
		mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
		along = spin * along;
		across = spin * across;
	} else {
		wide = vec2(0.75, 1.0 + 1.8 * flight * (1.0 - age)) * size * (1.0 - 0.4 * age);
	}
	vec2 corner = across * VERTEX.x * wide.x + along * VERTEX.y * wide.y;
	VERTEX = centre + vec3(corner, 0.0);
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float out_from = length(at);
	float shape;
	float white;
	if (mist > 0.5) {
		vec2 grain = at * vec2(3.4, 1.9) + vec2(seed * 31.0, seed * 17.0 - age * 1.5);
		float torn = noise(grain) * 0.5 + noise(grain * 2.9) * 0.3 + noise(grain * 7.3) * 0.2;
		// Holes open in it from the outside as it ages.
		float eaten = 0.25 + age * 0.45 + out_from * out_from * 0.35;
		shape = smoothstep(eaten - 0.1, eaten + 0.42, torn) * (1.0 - smoothstep(0.3, 1.0, out_from));
		white = smoothstep(0.45, 0.8, torn);
	} else {
		shape = 1.0 - smoothstep(0.35, 1.0, out_from);
		white = 1.0 - smoothstep(0.0, 0.7, length(at - vec2(-0.2, 0.3)));
	}
	float fade = smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.55, 1.0, age));
	ALBEDO = mix(mix(shade, lit, 0.55), lit * 1.08, white);
	ALPHA = shape * fade * strength;
}
