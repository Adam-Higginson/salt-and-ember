shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform int wave_count;
uniform vec4 wave_a[4];
uniform vec4 wave_b[4];
uniform float wave_time;
uniform float sea_level;
uniform float seconds;
uniform int mist_count;
uniform int splash_count;
uniform int first_frame;
uniform sampler2D flukes : filter_nearest, repeat_disable;

varying vec4 tint;

float random_value(float seed) {
	return fract(sin(seed * 12.9898) * 43758.5453);
}

// The same swell as the sea. The depth buffer clips falling spray at contact.
float surface(vec2 xz) {
	float level = sea_level;
	for (int i = 0; i < wave_count; i++) {
		float phase = wave_a[i].z * (dot(wave_a[i].xy, xz) - wave_a[i].w * wave_time);
		level += wave_b[i].x * sin(phase);
	}
	return level;
}

void vertex() {
	int id = INSTANCE_ID;
	float seed = float(id);
	float r = random_value(seed);
	float s = random_value(seed + 123.);
	vec3 pos = vec3(0.);
	vec2 size = vec2(0.);
	tint = vec4(.88, .94, 1., 0.);
	if (id < mist_count) {
		float launch = mix(4.63, 5.54, r);
		float age = clamp(seconds - launch, 0., 2.6);
		float lift = age * (mix(4., 7., s) - 1.87 * age);
		pos = vec3((random_value(seed + 81.) - .5) * 1.5 * age, 1.57 + lift,
				-16.65 + launch * 2.18 + age * (.34 + random_value(seed + 39.) * 2.));
		size = vec2((.12 + age * .72) * mix(.55, 1.35, random_value(seed + 55.)));
		tint = vec4(1., .86, .70, .39 * smoothstep(0., .16, age) * (1. - smoothstep(.6, 2.35, age)));
	} else if (id < mist_count + splash_count) {
		bool tail = id - mist_count < 660;
		float launch = tail ? mix(15.76, 16.48, r) : mix(3.9, 11.4, r);
		float age = seconds - launch;
		float speed = mix(1., tail ? 5.8 : 3., random_value(seed + 432.));
		if (age > 0. && age < speed / 4.9) {
			pos.x = tail ? mix(-3.6, 3.6, s) : mix(1., 2.1, s) * (id % 2 == 0 ? 1. : -1.);
			pos.z = tail ? mix(8., 11., random_value(seed + 347.)) : -17.8 + launch * 2.07;
			vec3 world = (MODEL_MATRIX * vec4(pos, 1.)).xyz;
			pos.y = surface(world.xz) - world.y + age * (speed - 4.9 * age);
			size = vec2(tail ? .16 : .12, .31);
			tint.a = .67;
		}
	} else {
		// Reconstruct each drop from the moving edge at release, then let it fall.
		int sample_id = (id - mist_count - splash_count) / 2;
		int width = textureSize(flukes, 0).x;
		int column = sample_id % width;
		int birth = int(seconds * 24.) - sample_id / width;
		if (birth > first_frame && birth < 388) {
			ivec2 pixel = ivec2(column, birth - first_frame);
			vec3 origin = texelFetch(flukes, pixel, 0).xyz;
			vec3 velocity = (origin - texelFetch(flukes, pixel - ivec2(0, 1), 0).xyz) * 21.;
			velocity.y = min(velocity.y * .08, 0.) - .58;
			float age = seconds - float(birth) / 24.;
			pos = origin + velocity * age;
			pos.y -= 4.9 * age * age;
			float j = float(column);
			float f = float(birth);
			pos.x += (sin(j * 4.1 + f * .56) * .25 + cos(j * .63) * .27) * age;
			pos.y += sin(j * 2.38 + f * 1.22) * age * .13;
			float flow = sin(j * .59 + f * .092) + sin(j * 2.44 - f * .23) + .6 * sin(j * .89 + f * .4);
			tint.a = (.035 + .49 * smoothstep(-.6, 1.35, flow)) * (1. - smoothstep(315., 375., f) * .94)
					* (.56 + .44 * smoothstep(-.55, .42, sin(j * .49 + 1.7)));
			size = vec2(.107 + .079 * abs(sin(j * .53)), .16 + age * .52);
			if (id % 2 == 1) {
				pos += vec3(sin(f), cos(j), sin(f + j)) * age * .39;
				size = vec2(.08, .14 + age * .21);
				tint.a *= 1.4;
			}
		}
	}
	if (tint.a < .01) {
		size = vec2(0.);
	}
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(pos, 1.) + vec4(VERTEX.xy * size, 0., 0.));
}

void fragment() {
	float falloff = 1. - smoothstep(0., .5, length(UV - .5));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * pow(falloff, tint.r > .95 ? 1.5 : .75);
}
