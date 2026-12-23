// The mist and the boiling water at the foot of a fall (Waterfall,
// scripts/terrain/waterfall.gd). Every puff is one square of a MultiMesh and
// looks after itself: where it is comes from the time and its own seed, so
// there is nothing to work out on the processor.
//
// A puff's place in the MultiMesh is the spot it rises from, its x axis how
// far that spot can wander across the fall and its z axis the way the water runs.
// INSTANCE_CUSTOM: x a seed; y what it is (0 boiling water at the foot, 1 mist);
// z its size in metres; w how high it climbs.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, specular_disabled;

global uniform vec2 wind_direction;
global uniform float wind_strength;

uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 colour : source_color = vec4(0.90, 0.95, 1.0, 1.0);
// How thick the mist and the boil are.
uniform float mist : hint_range(0.0, 1.0) = 0.15;
uniform float boil : hint_range(0.0, 1.0) = 0.72;
// How strongly the bow shows with the sun behind you (0 for none).
uniform float bow : hint_range(0.0, 2.0) = 0.26;
uniform float own_light : hint_range(0.0, 1.0) = 0.12;

// Flat: the same all over the puff. Blended across the square, the seed's last
// digits differ from pixel to pixel, and the hash turns that into stripes.
varying flat float age;
varying flat float kind;
varying flat float seed;


float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}


void vertex() {
	seed = INSTANCE_CUSTOM.x;
	kind = INSTANCE_CUSTOM.y;
	float life = mix(0.75, 4.2, kind) * (0.8 + 0.4 * hash(seed + 3.0));
	float clock = TIME / life + hash(seed);
	age = fract(clock);
	float turn = floor(clock);
	float a = hash(seed + turn * 0.37) - 0.5;
	float b = hash(seed * 1.7 + turn * 0.53);
	vec3 across = MODEL_MATRIX[0].xyz;
	vec3 flow = normalize(MODEL_MATRIX[2].xyz);
	float climb = INSTANCE_CUSTOM.w;
	vec3 at = MODEL_MATRIX[3].xyz + across * a * 2.0;
	// Boiling water leaps and falls back; mist rolls out, slows, and rises.
	float ease = 1.0 - (1.0 - age) * (1.0 - age);
	vec3 leap = vec3(0.0, climb * 4.0 * age * (1.0 - age) * (0.5 + b), 0.0) + flow * age * (0.45 + 0.5 * b);
	vec3 roll = vec3(0.0, climb * (0.25 * ease + 0.75 * age * age) * (0.6 + 0.8 * b), 0.0)
			+ flow * ease * (0.5 + b) * 1.1 + across * a * ease * 0.6;
	at += mix(leap, roll, kind);
	at.xz += wind_direction * wind_strength * 0.55 * age * age * kind;
	float size = INSTANCE_CUSTOM.z * mix(0.7 + 0.5 * age, 0.45 + 1.0 * ease, kind);
	// It faces you, turned its own way.
	float angle = hash(seed + 9.0) * TAU + (a * 0.8) * age;
	vec2 corner = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * VERTEX.xy;
	vec3 world = at + (INV_VIEW_MATRIX[0].xyz * corner.x + INV_VIEW_MATRIX[1].xyz * corner.y) * size;
	VERTEX = world;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
	NORMAL = INV_VIEW_MATRIX[2].xyz;
	UV2 = corner;
}


void fragment() {
	// A ball of cloud, its edge eaten away by two layers sliding past each other.
	vec2 p = UV * 2.0 - 1.0;
	float far = length(p);
	vec2 own = vec2(hash(seed + 1.0), hash(seed + 2.0));
	float cloud = texture(foam, UV * mix(0.55, 0.30, kind) + own + vec2(0.0, age * 0.16)).b;
	float froth = texture(foam, UV * mix(0.42, 0.22, kind) - own + vec2(age * 0.12, 0.0)).g;
	float shape = 1.0 - far + (cloud - 0.5) * 0.75 + (froth - 0.5) * mix(0.45, 0.15, kind);
	float soft = mix(0.62, 0.85, kind);
	float cover = smoothstep(0.12, 0.12 + soft, shape) * (1.0 - smoothstep(0.80, 1.0, far));
	float fade = smoothstep(0.0, 0.16, age) * (1.0 - smoothstep(0.35, 1.0, age));

	// It melts into whatever it touches, and before it can fill the picture.
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	float melt = smoothstep(0.0, mix(0.15, 0.7, kind), gap) * smoothstep(0.4, 1.8, -VERTEX.z);
	ALPHA = cover * fade * melt * mix(boil, mist, kind);

	// Round, so the sun lights one side of it.
	vec2 lean = UV2 * 1.7 + (vec2(cloud, froth) - 0.5) * 0.8;
	NORMAL = normalize(vec3(lean, 0.75));
	ALBEDO = colour.rgb * mix(0.72 + 0.35 * froth, 0.9, kind);
	EMISSION = ALBEDO * own_light;
	ROUGHNESS = 1.0;
}


void light() {
	float facing = clamp(dot(NORMAL, LIGHT) * 0.45 + 0.55, 0.0, 1.0);
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 6.0) * 0.9;
	vec3 lit = vec3(facing + through);
	if (LIGHT_IS_DIRECTIONAL) {
		// A bow hangs in the mist about 42 degrees from the point opposite the
		// sun, red outside and violet inside, so it moves as you do.
		float turn = degrees(acos(clamp(dot(VIEW, LIGHT), -1.0, 1.0)));
		vec3 band = (vec3(42.4, 41.2, 39.8) - turn) / 1.5;
		lit += exp(-band * band) * vec3(1.0, 0.85, 1.1) * bow * kind * 2.0;
	}
	// Mist hands light on from puff to puff, so the cliff's shadow never turns
	// it to smoke.
	DIFFUSE_LIGHT += lit * mix(ATTENUATION, 1.0, 0.6 * kind * float(LIGHT_IS_DIRECTIONAL))
			* LIGHT_COLOR / PI;
}
