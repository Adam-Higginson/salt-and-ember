shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 eye;
uniform float focus;
uniform float settling;
uniform float opening = 1.0;

float glow(float x) {
	return exp(-x * x);
}

// Tiny motes catch light on the inside of the glass, fixed to the barrel.
float dust(vec2 p) {
	vec2 cell = floor(p);
	vec3 seed = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	vec3 random = fract((seed.xxy + seed.yzz) * seed.zyx);
	vec2 delta = fract(p) - (random.xy * 0.7 + 0.15);
	return glow(length(delta) * 11.0) * smoothstep(0.76, 1.0, random.z);
}

// The barrel is in front of the image. Its reflections move with the eye,
// while the ships underneath stay aligned with the camera.
vec3 barrel(vec2 p, vec2 light) {
	vec2 q = p - eye * 1.7;
	float r = length(q);
	float direction = dot(q / max(r, 0.001), light);
	float warm = max(direction, 0.0);
	float cool = max(-direction, 0.0);
	float brass = 0.15 * glow((r - 1.045) * 18.0)
			+ 0.22 * glow((r - 1.16) * 14.0)
			+ 0.28 * glow((r - 1.32) * 11.0)
			+ 0.62 * glow((r - 1.34) * 37.0) * pow(warm, 120.0);
	vec3 metal = vec3(0.013, 0.009, 0.012);
	metal += vec3(1.0, 0.53, 0.21) * brass * pow(warm, 9.0);
	metal += vec3(0.04, 0.11, 0.16) * glow((r - 1.24) * 19.0) * pow(cool, 14.0);
	return metal;
}

void fragment() {
	// One unit is one radius in pixels, including on narrow windows.
	vec2 scale = SCREEN_PIXEL_SIZE * (opening * 0.484 / max(SCREEN_PIXEL_SIZE.x, SCREEN_PIXEL_SIZE.y));
	vec2 p = (SCREEN_UV - 0.5) / scale;
	float r = length(p);
	vec2 light = normalize(vec2(-0.86, -0.51) + eye * 3.0);
	// Use the sky in the current view to light the rim. It goes quiet at dusk.
	vec3 sky = textureLod(scene, vec2(0.48, 0.12), 7.0).rgb;
	float exposure = smoothstep(0.05, 0.68, dot(sky, vec3(0.3, 0.6, 0.1)));
	vec3 result = barrel(p, light) * (0.4 + 0.6 * exposure);
	float flecks = dust(p * 45.0) * glow((r - 1.22) * 5.0)
			* glow(length(p - light) * 2.1);
	result += vec3(0.4, 0.24, 0.1) * flecks * exposure;
	if (r < 1.06) {
		float edge = smoothstep(0.69, 1.02, r);
		vec2 uv = SCREEN_UV - p * scale * (0.034 * edge * edge);
		vec2 split = p * scale * edge * 0.006;
		float blur = 2.1 * edge * edge + settling * 1.8 + (1.0 - focus) * 0.12;
		vec3 glass = textureLod(scene, uv, blur).rgb;
		glass.r = textureLod(scene, uv + split, blur).r;
		glass.b = textureLod(scene, uv - split, blur).b;
		glass = (glass - 0.42) * 1.09 + 0.42;
		glass *= 1.0 - 0.18 * edge - 0.33 * smoothstep(0.86, 1.05, length(p + eye));

		// Two defocused internal reflections and the coloured lip of the lens.
		float flare = exposure * glow(length(p - light) * 4.3);
		glass += vec3(1.0, 0.52, 0.22) * (0.39 * flare
				+ 0.11 * exposure * glow(length(p - light * 0.82) * 36.0));
		glass += vec3(0.06, 0.13, 0.17) * glow(length(p + light * 0.92) * 6.0);
		vec3 aperture = 1.0 - smoothstep(vec3(0.982), vec3(1.012),
				vec3(r) + vec3(-0.006, 0.0, 0.004));
		result = mix(result, glass, aperture);
		result += vec3(1.0, 0.60, 0.26) * flare * glow((r - 1.0) * 32.0) * 0.75;
	}
	COLOR = vec4(result, 1.0);
}
