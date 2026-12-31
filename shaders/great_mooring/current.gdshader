shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D zbuf : hint_depth_texture, repeat_disable, filter_nearest;
// Anisotropic, or the ripples blur away to nothing for a camera just above the water.
uniform sampler2D wash : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 body : source_color;
uniform bool cascade;

varying vec3 p;
varying vec3 ext;
varying vec3 local;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 scale_m = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
			length(MODEL_MATRIX[2].xyz));
	local = VERTEX * scale_m;
	// Multimeshes scale a unit cube. Separate flood planes have sized BoxMeshes.
	ext = 2.0 * abs(local);
}

float grain(vec2 a) {
	return texture(wash, a).r;
}

vec3 waterfall(float time, float shore, vec3 bed) {
	float u = p.x + p.z;
	// Broad green sheets, fraying into fast silver threads as they drop.
	float stream = grain(vec2(u * 0.051, p.y * 0.019 + time * 0.044));
	float thread = grain(vec2(u * 0.19 + stream * 0.068, p.y * 0.042 + time * 0.175));
	float fast = grain(vec2(u * 0.73 + thread * 0.078, p.y * 0.181 + time * 0.73));
	float height = local.y / max(ext.y, 0.001) + 0.5;
	float impact = 1.0 - smoothstep(0.08, 0.27, height + (fast - 0.5) * 0.18);
	float crest = smoothstep(0.91, 1.03, height + (thread - 0.5) * 0.15);
	float swell = grain(vec2(u * 0.034, p.y * 0.036 + time * 0.098));
	float lace = mix(stream * 0.4 + thread * 0.28 + fast * 0.16 + swell * 0.16,
			fast, impact * 0.78);
	float foam = smoothstep(0.48, 0.82, lace + impact * 0.108 + crest * 0.064 + shore * 0.073);
	vec3 deep = mix(vec3(0.007, 0.083, 0.084), vec3(0.008, 0.206, 0.13), body.g);
	vec3 veil = mix(deep, vec3(0.128, 0.325, 0.316), smoothstep(0.42, 0.68, lace));
	veil = mix(veil, bed, 0.34 * (1.0 - foam));
	// Deep cavern falls catch less daylight than the mill entrance.
	float cavern = smoothstep(7.1, 9.0, ext.y) + (ext.x < 0.28 ? 0.72 : 0.0);
	float drop = clamp(cavern, 0.0, 1.0);
	veil = mix(veil, vec3(0.006, 0.056, 0.081), drop * (0.94 - 0.45 * swell));
	float drift = 1.0 - smoothstep(-2.0, 2.6, p.y + 1.5 * (swell - 0.5));
	float spume = foam * mix(0.48, 0.27, drop) + impact * fast * 0.23;
	return veil + vec3(0.59, 0.79, 0.88) * (spume + 0.29 * drop * drift * fast);
}

void fragment() {
	float d = texture(zbuf, SCREEN_UV).x;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float depth = max(0.0, VERTEX.z - back.z / back.w);
	float shore = 1.0 - smoothstep(0.04, 0.58, depth);
	bool falling = cascade || (ext.y > min(ext.x, ext.z) * 1.4 && ext.y > 0.9);
	if (falling) {
		ALBEDO = waterfall(TIME, shore, textureLod(scene, SCREEN_UV, 1.1).rgb);
	} else {
		float lake = 1.0 - smoothstep(0.042, 0.057, body.g);
		vec2 uv = p.xz * mix(vec2(1.0), vec2(0.27, 0.81), lake);
		float t = TIME * 0.018;
		float a = grain(uv * vec2(0.039, 0.064) + vec2(t * 0.47, t * 0.19));
		float b = grain(uv * vec2(0.048, 0.085) - vec2(t * 0.4, t * 0.76) + a * 0.062);
		float c = grain(uv * vec2(0.19 + 0.046 * lake, 0.24 + 0.42 * lake)
				+ b * 0.032 + vec2(t, t * 1.43));
		float rip = (a + b + c - 1.5);
		float daylight = smoothstep(0.06, 0.26, body.g);
		float spray = smoothstep(0.5, 0.63, body.g);
		if (spray > 0.5 && ext.x > 1.0) {
			// Only the ragged foam cap of each splash shows above the water.
			vec2 radius = local.xz * 2.0 / max(ext.xz, vec2(0.001));
			if (length(radius) > 0.82 + (c - 0.5) * 0.57 || local.y < 0.0) {
				discard;
			}
		}
		float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);

		// Bend the light into broken ribbons, keeping the lake under the roots still.
		float line = min(abs(a - 0.51 + (b - 0.5) * 0.45), abs(b - 0.49 + (c - 0.5) * 0.18));
		float caustic = 1.0 - smoothstep(0.0, 0.038, line);
		caustic *= smoothstep(0.41, 0.63, c * 0.43 + a * 0.57);
		float glint = smoothstep(0.42, 0.61, rip);
		vec2 offset = vec2(a - b, rip) * vec2(0.015, 0.053);
		vec3 bed = textureLod(scene, SCREEN_UV + offset * 0.22, 0.5).rgb;
		vec3 sea = body * vec3(0.42, 0.52, 0.45) * max(0.26, 0.83 + rip * 0.63);
		sea += vec3(0.004, 0.043, 0.044) * max(0.0, a + b - 0.69) * (1.0 - lake * 0.92);
		sea = mix(sea, bed * vec3(0.52, 0.9, 0.89), 0.42 * exp(-depth * 0.91));
		sea += (vec3(0.56, 0.82, 0.40) * caustic + vec3(0.22, 0.54, 0.51) * glint)
				* mix(0.045, 0.24, daylight) * (1.0 - lake * 0.94);

		// Read up the screen from the water, fading to cool haze off screen.
		vec2 mirror_uv = SCREEN_UV - vec2(0.0, 0.069 + 0.19 * abs(VIEW.y)) + offset;
		vec3 reflected = textureLod(scene, mirror_uv, 1.72).rgb;
		float mask = smoothstep(0.0, 0.16, mirror_uv.y);
		sea += min(reflected, vec3(1.6)) * (0.10 + 0.46 * fresnel) * mask;
		sea += vec3(0.009, 0.033, 0.049) * fresnel;
		float crest = smoothstep(0.59, 0.73, c + (a - 0.5) * 0.54);
		sea += lake * crest * vec3(0.016, 0.059, 0.071) * (0.31 + fresnel);

		// Close to, the surface is broken into small ripples that catch the lamps.
		float close = 1.0 - smoothstep(2.0, 13.0, -VERTEX.z);
		float fine = grain(p.xz * vec2(0.52, 0.61) + vec2(t * 3.1, -t * 2.3) + (a - b) * 0.21);
		float lift = smoothstep(0.54, 0.74, fine * 0.62 + a * 0.38);
		sea += close * lift * (vec3(0.016, 0.066, 0.074) + 0.32 * min(reflected, vec3(1.0)));
		sea *= 1.0 - close * 0.2 * smoothstep(0.5, 0.36, fine);
		// From just above it, only the ripples' faces are seen: short dark and light strokes.
		float skim = pow(1.0 - clamp(abs(VIEW.y), 0.0, 1.0), 4.0);
		float low = textureLod(wash, p.xz * vec2(0.86, 0.94) + vec2(-t * 3.4, t * 2.6)
				+ (fine - 0.5) * 0.16, clamp(-VERTEX.z * 0.35, 0.0, 3.0)).r;
		float stroke = smoothstep(0.5, 0.6, low * 0.7 + fine * 0.3);
		sea *= 1.0 - 0.38 * skim * close * smoothstep(0.52, 0.38, low);
		sea += skim * close * stroke * (vec3(0.03, 0.09, 0.1) + 0.45 * min(reflected, vec3(1.0)));

		// Fine contact line with separate patches of churn against the walls.
		float froth = smoothstep(0.55, 0.68, c * 0.62 + a * 0.38 + shore * 0.19 + spray * 0.09);
		float edge = 1.0 - smoothstep(0.0, 0.16, depth);
		float foam = edge * 0.068 + froth * max(shore, spray) * 0.27;
		sea += vec3(0.61, 0.88, 0.87) * foam * (1.0 - lake * 0.62);
		ALBEDO = sea;
	}
}
