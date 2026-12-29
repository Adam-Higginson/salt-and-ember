// The oak's grain is unwrapped along each curving limb, in metres.
shader_type spatial;
render_mode diffuse_burley, cull_disabled;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool cushion = false;
uniform int fungus = 0;
varying vec3 limb;
varying vec3 pos;
varying vec3 world_normal;

void vertex() {
	limb = VERTEX;
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

// Mirror the borders, then break the symmetry with the next scale of grain.
vec2 mirrored(vec2 p) {
	return abs(fract(p * 0.5) * 2.0 - 1.0);
}

void fragment() {
	vec2 st = UV + vec2(0.014 * sin(UV.y * 8.2 + sin(21.0 * UV.x)), 0.0);
	vec3 bark = mix(texture(grain, mirrored(st)).rgb,
			texture(grain, mirrored(st), 1.6).rgb, 0.24);
	vec3 flake = texture(grain, mirrored(st * 2.73 + vec2(0.19, 0.82))).rgb;
	float cut = dot(bark, vec3(0.30, 0.57, 0.13));
	float detail = dot(flake, vec3(0.30, 0.57, 0.13));
	// Relief from the paint on the final curved mesh, including the root forks.
	float height = 0.009 * cut + 0.0026 * detail;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 b = cross(dy, NORMAL);
	vec3 t = cross(NORMAL, dx);
	float det = dot(dx, b);
	vec3 slope = b * dFdx(height) + t * dFdy(height);
	NORMAL = normalize(NORMAL - slope * sign(det) / max(0.0000001, abs(det)));

	vec3 up = normalize(world_normal);
	vec2 floor_uv = pos.xz * 0.131 + pos.y * vec2(0.055, -0.032);
	float shade = texture(grain, mirrored(floor_uv)).g;
	float soft = texture(grain, mirrored(floor_uv * 0.47 + vec2(0.2, 0.17))).r;
	float leaf = smoothstep(0.16, 0.39, shade * 0.72 + soft * 0.45 + detail * 0.23);
	vec3 dry = mix(bark, vec3(cut), 0.24) * vec3(0.72, 0.84, 0.99);
	dry *= (0.84 + detail * 0.81) * (0.81 + soft * 0.57);
	float moss = smoothstep(0.55, 0.74, up.y * 0.41 + soft * 0.72 + shade * 0.65 +
			0.3 * detail + 0.11 * smoothstep(9.5, 10.7, pos.y));
	if (cushion) {
		moss = 0.35 + 0.62 * leaf;
	}
	// Anchor lichen across the forks independently of each limb's grain direction.
	float fleck = texture(grain, mirrored(pos.zy * 0.33 + pos.x * 0.19)).g;
	moss = max(moss, smoothstep(0.32, 0.54, fleck + soft * 0.62) * 0.76);
	float collar = length((limb - vec3(0.34, 8.68, -3.07)) * vec3(0.8, 3.7, 1.2));
	moss = max(moss, 0.94 * (1.0 - smoothstep(0.51, 1.11, collar - fleck * 1.4)));
	vec3 green = mix(vec3(0.023, 0.044, 0.011), vec3(0.115, 0.16, 0.026),
			smoothstep(0.1, 0.38, fleck + 0.38 * shade));
	vec3 paint = mix(dry, green, moss);
	float top = smoothstep(0.05, 0.92, dot(up, normalize(vec3(-0.64, 1.0, 0.18))));
	ALBEDO = paint * (0.71 + 0.38 * leaf);
	EMISSION = paint * (0.1 + top * (0.11 + 0.55 * leaf)) * vec3(1.0, 0.80, 0.50);
	ROUGHNESS = 0.92;
	SPECULAR = 0.10;
	if (fungus != 0) {
		float bloom = texture(grain, mirrored(pos.xz * 0.58 + pos.y * 0.34)).r;
		float centre = smoothstep(0.82, 1.0, abs(up.y) + bloom * 0.19);
		vec3 ochre = mix(vec3(0.37, 0.099, 0.019), vec3(0.142, 0.032, 0.011), centre);
		vec3 rim = vec3(0.61, 0.38, 0.16);
		ALBEDO = (fungus == 1 ? ochre : rim) * (0.72 + 1.26 * bloom);
		EMISSION = vec3(0.0);
	}
}
