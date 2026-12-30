shader_type spatial;
render_mode specular_schlick_ggx;

uniform bool brass = false;
instance uniform float flash = 0.0;
varying vec3 local;

// Soft, irregular facets under the polished surface.
float wash(vec2 p) {
	return sin(p.x + sin(p.y * 1.5)) * cos(p.y - sin(p.x * 0.7));
}

void vertex() {
	local = VERTEX / 0.21;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 r = reflect(-VIEW, n);
	float edge = 1.0 - max(dot(n, VIEW), 0.0);
	vec2 p = vec2(local.x + local.z, local.y);
	float flecks = wash(p * 19.0) * 0.6 + wash(p * 37.0) * 0.4;
	float sky = smoothstep(0.24, 0.68, r.y + 0.07 * flecks);
	float sun = pow(max(dot(r, normalize(vec3(-0.52, 0.68, 0.5))), 0.0), 42.0);
	if (brass) {
		float shine = 0.5 + 0.5 * sin(r.x * 9.0 + flecks * 0.8 + r.y);
		ALBEDO = mix(vec3(0.37,0.12,0.021), vec3(1.0,0.57,0.12),
				clamp(0.28 + 0.42 * shine + 0.22 * flecks + 0.3 * sky, 0.0, 1.0));
		METALLIC = 0.47;
		ROUGHNESS = 0.32 + 0.08 * flecks;
		EMISSION = ALBEDO * (0.19 + 0.19 * shine) + vec3(1.0,0.78,0.39)
				* (sun + flash + 0.39 * pow(shine, 16.0));
	} else {
		// A refracted pool painted inside the solid lens. No screen texture needed.
		vec2 q = p + r.xy * 0.19;
		float current = wash(q * 6.0 + TIME * 0.44) + wash(q.yx * 9.0 - TIME * 0.32);
		float caustic = pow(max(0.0, 1.0 - abs(current)), 5.0);
		float pool = smoothstep(0.12, 0.92, -q.y + 0.11 * current);
		vec3 centre = mix(vec3(0.004,0.30,0.22), vec3(0.11,0.92,0.52), pool);
		centre *= 0.86 + 0.12 * current + 0.06 * flecks;
		centre += vec3(0.28,0.65,0.46) * (0.18 + pool) * caustic;
		vec3 tint = mix(centre, vec3(0.001,0.047,0.065), smoothstep(0.06,0.73,edge));
		ALBEDO = tint * 0.43;
		EMISSION = tint * 0.58 + vec3(0.53,0.94,0.91)
				* (sky * 0.24 + pow(edge, 5.0) * 0.65 + flash * 0.4)
				+ vec3(1.0,0.96,0.75) * sun * 1.9;
		ROUGHNESS = 0.21;
	}
}
