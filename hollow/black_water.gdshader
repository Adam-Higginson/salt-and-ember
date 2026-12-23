// The water the Hollow's own place stands on: black, still, and deep. You walk
// on it. It shows what hangs below it, everything that stands on it upside down
// (the picture a camera under it takes), and rings where anything treads.
shader_type spatial;
render_mode cull_back, depth_draw_never, fog_disabled;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.012, 0.013, 0.024);
uniform vec3 mist : source_color = vec3(0.09, 0.08, 0.13);
uniform float mist_begin = 6.0;
uniform float mist_end = 27.0;
uniform float mist_curve = 1.5;
// How quickly the dark takes what is below, for each metre looked through.
uniform float murk = 0.02;
// What a camera mirrored in the water sees, in linear light.
uniform sampler2D mirror : filter_linear, repeat_disable;
// How much of it shows looking straight down, and along the water.
uniform float glass_down = 0.3;
uniform float glass_along = 0.92;
// Where feet have come down: x and z, how long ago, and how heavily.
uniform vec4 treads[12];

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world.xz;
	vec2 slope = vec2(texture(field, at * 0.05 + TIME * 0.004).r,
			texture(field, at * 0.05 + 0.37 - TIME * 0.005).r) - 0.5;
	slope *= 0.05;
	float shine = 0.0;
	for (int i = 0; i < 12; i++) {
		float age = treads[i].z;
		if (age > 2.6 || treads[i].w <= 0.0) {
			continue;
		}
		vec2 out_from = at - treads[i].xy;
		float far = length(out_from);
		float ring = 0.12 + age * 1.15;
		float near = smoothstep(0.42, 0.0, abs(far - ring));
		float wave = sin((far - ring) * 26.0) * near * treads[i].w * (1.0 - age / 2.6);
		slope += out_from / (far + 0.01) * wave * 0.2;
		shine += max(wave, 0.0) * 0.32;
	}
	vec3 up = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	vec2 bent = SCREEN_UV + slope * 0.16;
	float raw = texture(depth_texture, bent).r;
	vec4 solid = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, raw, 1.0);
	float through = -solid.z / solid.w + VERTEX.z;
	if (through < 0.0) {
		bent = SCREEN_UV;
		raw = texture(depth_texture, bent).r;
		solid = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, raw, 1.0);
		through = max(-solid.z / solid.w + VERTEX.z, 0.0);
	}
	vec3 below = textureLod(screen_texture, bent, 0.0).rgb;
	vec3 seen = mix(deep, below, exp(-through * murk));
	float lean = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glance = pow(lean, 5.0);
	// The mirrored picture is upside down. It shivers along your line of sight.
	vec2 there = vec2(SCREEN_UV.x + slope.x * 0.1, 1.0 - SCREEN_UV.y + slope.y * 0.3);
	vec3 above = textureLod(mirror, clamp(there, vec2(0.001), vec2(0.999)), 0.0).rgb;
	float misted = pow(smoothstep(mist_begin, mist_end, length(VERTEX)), mist_curve);
	ALBEDO = vec3(0.0);
	vec3 both = mix(seen, above, mix(glass_down, glass_along, pow(lean, 1.6)));
	EMISSION = mix(both + mist * (glance * 0.2 + shine), mist, misted * 0.85);
	// The mirror already has the lamps in it.
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
