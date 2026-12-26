shader_type spatial;
render_mode cull_disabled;

global uniform float wind_strength;
global uniform float wind_gust;

// The right edge is laced to the staff. Travel runs from the hoist to the fly.
vec3 sail(vec2 uv) {
	float u = 1.0 - uv.x;
	float v = uv.y;
	float breeze = clamp(wind_strength * (0.60 + 0.55 * wind_gust), 0.0, 1.35);
	float phase = TIME * 3.85 - u * 8.6 + 0.65 * sin(TIME * 1.7 - 4.0 * u);
	float roll = sin(phase + v * 1.15);
	float ripple = sin(phase * 2.2 - v * 2.7 + TIME);
	float snap = sin(phase * 3.1 + TIME * 4.0 + v * 3.5);
	float loose = u * u;
	float fold = (0.042 + 0.083 * breeze) * roll + 0.034 * ripple;
	float fly = loose * smoothstep(0.45, 1.0, wind_gust) * breeze * snap;
	float fray = pow(max(u, 0.0), 12.0) * (0.008 * sin(v * 39.0) + 0.004 * sin(v * 91.0)
			+ 0.115 * exp(-abs(v - 0.67) * 29.0) + 0.052 * exp(-abs(v - 0.17) * 35.0));
	float droop = u * (0.33 - 0.218 * min(1.28, breeze)) + 0.037 * sin(u * PI);
	return vec3(0.55 - 1.1 * u + fray + loose * (0.04 + 0.014 * ripple),
			(0.5 - v) * 0.56 - droop + loose * (0.036 * ripple + 0.025 * fly),
			u * fold + 0.036 * fly + 0.017 * sin(v * 13.0 - u * 5.0) * sin(PI * u));
}

void vertex() {
	VERTEX = sail(UV);
	vec3 across = sail(UV + vec2(0.002, 0.0)) - VERTEX;
	vec3 down = sail(UV + vec2(0.0, 0.002)) - VERTEX;
	NORMAL = normalize(cross(down, across));
}

void fragment() {
	vec2 p = vec2(1.0 - UV.x, UV.y);
	vec2 arch = (p - vec2(0.47, 0.52)) * vec2(1.52, 1.0);
	arch.y = min(arch.y, 0.0);
	float band = abs(length(arch) - 0.275) - 0.065;
	float aa = max(fwidth(band), 0.001);
	float edge = min(min(p.y, 1.0 - p.y), (1.0 - p.x) * 2.0);
	float hem = 1.0 - smoothstep(0.043, 0.049, edge);
	float seam = min(abs(edge - 0.03), abs(band + 0.012));
	float stitch = (1.0 - smoothstep(0.002, 0.007, seam)) *
			smoothstep(-0.2, 0.2, sin(330.0 * p.x + 186.0 * p.y));
	vec3 cloth = mix(vec3(0.025, 0.095, 0.224), vec3(0.09, 0.28, 0.45), p.x);
	cloth *= 0.94 + 0.06 * sin(34.0 * p.x + 2.0 * sin(10.0 * p.y));
	cloth = mix(cloth, vec3(0.87, 0.75, 0.52), 1.0 - smoothstep(-aa, aa, band));
	cloth = mix(cloth, vec3(0.41, 0.24, 0.105), hem * 0.56);
	cloth = mix(cloth, vec3(0.76, 0.61, 0.37), 1.0 - smoothstep(0.06, 0.065, p.x));
	float weave = sin(365.0 * p.x) * sin(205.0 * p.y);
	cloth *= 1.0 + 0.07 * weave * (1.0 - smoothstep(0.002, 0.006, fwidth(p.x)));
	cloth += 0.26 * stitch;
	ALBEDO = cloth;
	EMISSION = cloth * 0.24;
	ROUGHNESS = 0.94;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
