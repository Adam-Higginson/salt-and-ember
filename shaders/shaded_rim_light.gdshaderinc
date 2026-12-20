// Godot's own lighting, with one change: the rim light takes the light's
// shadow (#639).
//
// Godot adds a material's built-in RIM for every light without the light's
// shadow, so a plant deep in the shade of a wood or a cliff still glows with
// the sun's rim. A shader that includes this lights itself the way Godot
// would (Burley diffuse, back light, Schlick-GGX specular: the defaults) and
// multiplies the rim by ATTENUATION, which carries the shadow. Sunlit, it
// looks as before; in shadow the false glow goes.
//
// To use it: include this file and, in fragment(), set `shaded_rim` and
// `shaded_rim_tint` (what RIM and RIM_TINT were) and `shaded_backlight` (what
// BACKLIGHT was). Keep setting SPECULAR as before, since Godot still weighs the
// sky's reflections by it outside light(), and copy it into `shaded_specular`
// for the direct highlights here. Leave RIM, RIM_TINT and BACKLIGHT unset. A
// shader with its own light() can't use this.

varying float shaded_rim;
varying float shaded_rim_tint;
varying float shaded_specular;
varying vec3 shaded_backlight;


float shaded_schlick(float u) {
	float m = clamp(1.0 - u, 0.0, 1.0);
	float m2 = m * m;
	return m2 * m2 * m;
}


void light() {
	vec3 h = normalize(VIEW + LIGHT);
	float n_dot_l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float n_dot_v = max(dot(NORMAL, VIEW), 1e-4);
	float l_dot_h = clamp(dot(LIGHT, h), 0.0, 1.0);
	float n_dot_h = clamp(dot(NORMAL, h), 0.0, 1.0);
	// Burley diffuse, as Godot draws it.
	float fd90_minus_1 = 2.0 * l_dot_h * l_dot_h * ROUGHNESS - 0.5;
	float fd_v = 1.0 + fd90_minus_1 * shaded_schlick(n_dot_v);
	float fd_l = 1.0 + fd90_minus_1 * shaded_schlick(n_dot_l);
	float diffuse = (1.0 / PI) * fd_v * fd_l * n_dot_l;
	DIFFUSE_LIGHT += LIGHT_COLOR * diffuse * ATTENUATION;
	// Light through the leaf from behind.
	DIFFUSE_LIGHT += LIGHT_COLOR * (vec3(1.0 / PI) - diffuse) * shaded_backlight * ATTENUATION;
	// The rim, now in the light's shadow too.
	float rim = pow(max(1e-4, 1.0 - n_dot_v), max(0.0, (1.0 - ROUGHNESS) * 16.0));
	DIFFUSE_LIGHT += rim * shaded_rim * mix(vec3(1.0), ALBEDO, shaded_rim_tint) * LIGHT_COLOR
			* ATTENUATION;
	// Schlick-GGX specular, as Godot draws it.
	if (ROUGHNESS > 0.0) {
		float alpha = ROUGHNESS * ROUGHNESS;
		float a = n_dot_h * alpha;
		float k = alpha / (1.0 - n_dot_h * n_dot_h + a * a);
		float d = k * k * (1.0 / PI);
		float g = 0.5 / mix(2.0 * n_dot_l * n_dot_v, n_dot_l + n_dot_v, alpha);
		vec3 f0 = vec3(0.16 * shaded_specular * shaded_specular);
		float f90 = clamp(dot(f0, vec3(50.0 * 0.33)), 0.0, 1.0);
		float lh5 = shaded_schlick(l_dot_h);
		vec3 f = f0 * (1.0 - lh5) + vec3(f90 * lh5);
		SPECULAR_LIGHT += n_dot_l * d * f * g * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT;
	}
}
