// Salt-bleached splinters expose the fresh wood beneath the blue paint.
shader_type spatial;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tier = 0.0;
varying vec3 plank;

void vertex() {
	plank = VERTEX;
}

void fragment() {
	vec2 p = plank.xy + vec2(0.0, plank.z * 0.35);
	vec3 grain = texture(timber, p * vec2(0.74, 2.2) + tier * 0.47).rgb;
	float wood = dot(grain, vec3(0.35, 0.50, 0.15));
	float fray = texture(timber, p * vec2(1.5, 9.0)).r;
	float rim = smoothstep(0.042, 0.068, abs(plank.y) + 0.018 * fray);
	vec3 paint = mix(vec3(0.036, 0.156, 0.17), vec3(0.45, 0.195, 0.049), tier);
	vec3 raw = vec3(0.85, 0.49, 0.19);
	vec3 base = mix(paint, raw, max(rim, smoothstep(0.48, 0.71, wood + fray * 0.24)));
	// The arcs line up across the crossed boards in bow space.
	float a = mix(-0.12, 0.19, tier);
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * plank.xy;
	q.y += (tier - 0.5) * 0.18;
	float score = abs(q.x + 0.55 * q.y - 0.65 * q.y * q.y + (fray - 0.4) * 0.021);
	float gouge = min(score, abs(score - 0.115));
	float width = 0.032 - 0.075 * abs(q.y);
	float aa = max(0.002, fwidth(q.x));
	base = mix(base, raw, 1.0 - smoothstep(width, width + aa, gouge));
	base = mix(base, vec3(0.055, 0.016, 0.004), 1.0 - smoothstep(width * 0.44, width * 0.44 + aa, gouge));
	ALBEDO = base * (0.59 + 1.23 * wood);
	ROUGHNESS = 0.9;
}
