shader_type spatial;
render_mode specular_schlick_ggx;

uniform bool brass = false;
instance uniform float flash = 0.0;
varying vec3 local;

void vertex() {
	local = VERTEX / 0.21;
}

float grain(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1, 0)), f.x),
			mix(grain(i + vec2(0, 1)), grain(i + 1.0), f.x), f.y);
}

// Intersection with tiny pockets of air suspended inside the glass. A dark
// crescent and a point of light sit on opposite sides of each one.
vec3 bubble(vec3 centre, float radius, vec3 ray) {
	vec3 to_air = centre - local;
	float along = dot(ray, to_air);
	vec3 offset = ray * along - to_air;
	float d = length(offset) / radius;
	float rim = 1.0 - smoothstep(0.03, 0.26, abs(d - 0.80));
	float cap = smoothstep(-0.25, 0.63, offset.y / radius);
	return vec3(0.72, 1.0, 0.89) * rim * (cap * 1.2 - 0.13) * step(0.0, along);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 r = reflect(-VIEW, n);
	float edge = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	vec2 p = vec2(local.x + local.z * 0.8, local.y);
	float fleck = wash(p * 23.0) - 0.5;
	float detail = wash(p * 72.0) - 0.5;
	float sun = max(dot(r, normalize(vec3(-0.52, 0.68, 0.5))), 0.0);
	vec3 champagne = vec3(1.0, 0.82, 0.48);
	if (brass) {
		// Compare the struck surface with the uncut curve of the die.
		float h = local.y - 0.04;
		float depth = 0.78 + 0.114*h - 0.48*h*h - length(local.xz * vec2(1.0, 2.0));
		float cut = smoothstep(0.006, 0.032, depth);
		float rim = smoothstep(0.166, 0.18, abs(h));
		float pits = smoothstep(0.18, 0.46, detail + fleck * 0.5);
		float facet = wash(p * vec2(11.0, 13.0)) + fleck * 0.36 + detail * 0.18;
		float strip = r.x + 0.33 * r.y + 0.42 * facet;
		float shine = smoothstep(0.55, 0.98, cos(strip * 6.0));
		float patina = clamp(0.17 + facet * 0.58 + 0.28 * r.y - pits * 0.38, 0.0, 1.0);
		vec3 metal = mix(vec3(0.29,0.083,0.018), vec3(0.97,0.58,0.15), patina);
		metal = mix(metal, vec3(0.055,0.019,0.009), cut);
		ALBEDO = metal;
		METALLIC = 0.65;
		ROUGHNESS = 0.32 + 0.08 * detail + 0.29 * cut;
		EMISSION = metal * 0.32 + champagne * (1.0 - cut) *
				(0.33 * shine * facet + 0.30 * rim + 0.95 * pow(sun, 22.0) + flash);
	} else {
		// Sample several depths along the refracted eye ray. Keep the lens
		// opaque so it holds its colour against bright water and white foam.
		vec3 ray = normalize(transpose(mat3(MODEL_MATRIX)) *
				mat3(INV_VIEW_MATRIX) * refract(-VIEW, n, 0.69));
		vec3 unit = vec3(1.35, 1.0, 3.1);
		vec3 slope = ray * unit;
		float thickness = clamp(-2.0 * dot(local * unit, slope) / dot(slope, slope), 0.04, 1.4);
		vec3 far_side = local + ray * thickness;
		vec3 core = mix(local, far_side, 0.58);
		vec2 q = vec2(far_side.x + far_side.z * 0.91, far_side.y);
		vec2 drift = vec2(TIME * 0.09, -TIME * 0.065);
		float swirl = wash(q * 4.0 + drift) + 0.36 * wash(q * 12.0 - drift);
		float ripple = wash(core.xy * 8.0 + core.z * 5.0 - drift + swirl);
		float fire = smoothstep(0.49, 1.28, swirl + 0.13 * ripple);
		float seam = pow(1.0 - min(1.0, abs(swirl - 0.68)), 26.0);
		float veins = pow(1.0 - abs(ripple - 0.52), 34.0);
		float tip = smoothstep(0.16, 0.90, -local.y + 0.22 * (swirl - 0.5));
		float shade = smoothstep(0.0, 0.20, abs(local.y - 0.04) - 0.18);
		float pool = clamp(0.27 + 0.29 * fire + 0.22 * ripple + 0.08 * fleck, 0.0, 1.0);
		vec3 deep = mix(vec3(0.001,0.044,0.046), vec3(0.002,0.50,0.30), pool * pool);
		vec3 mint = vec3(0.16, 1.0, 0.59);
		vec3 body = deep * (0.48 + 0.52 * shade) + mint * tip * (0.028 + fire * 0.24);
		float facet = smoothstep(0.68, 0.91, abs(far_side.x) + abs(far_side.y) * 0.57);
		body += mint * facet * (0.12 + 0.46 * fire) * shade;
		body += mint * (seam * (0.04 + 0.15 * tip) + veins * 0.10) * shade;
		body += mint * pow(max(0.0, 1.0 - abs(far_side.y + 0.70)), 2.0) * tip * 0.19;
		// A narrow secondary reflection opposite the highlight, fractured
		// by fine facets where the lens tapers into the point.
		float diagonal = dot(n.xy, vec2(0.82, -0.56)) + fleck * 0.09;
		float sliver = smoothstep(0.31, 0.64, diagonal) * (1.0 - smoothstep(0.68,0.96,diagonal));
		float brush = wash(vec2(p.x - p.y, p.x + p.y) * vec2(41.0, 9.0));
		body += vec3(0.33,0.81,0.36) * sliver * shade * (0.16 + brush * brush + 0.28 * fire);
		body += vec3(0.48,0.81,0.54) * smoothstep(0.78, 0.96, brush) * (0.15 + sliver);
		body *= 1.0 - 0.85 * smoothstep(0.18, 0.68, edge);
		// The reflected sky breaks at the horizon. Confine the warm sun to a
		// small polished plane, with a broader, dimmer reflection around it.
		float sky = smoothstep(0.54, 0.58, r.y + fleck * 0.09 + detail * 0.016);
		vec3 reflected = vec3(0.38,0.81,0.86) * sky * (0.09 + 0.13 * ripple);
		reflected += vec3(0.8,1.0,0.94) * pow(edge, 4.0) * (0.4 + sky);
		reflected += vec3(1.0,0.95,0.75) * (0.29 * pow(sun, 27.0) + 2.8 * pow(sun, 250.0));
		float close_up = 1.0 - smoothstep(1.1, 3.2, length(VERTEX));
		// Ease the distortion at grazing angles so the air stays round.
		vec3 sight = normalize(transpose(mat3(MODEL_MATRIX)) * mat3(INV_VIEW_MATRIX) * -VIEW);
		vec3 air_ray = normalize(mix(sight, ray, 0.32));
		vec3 air = bubble(vec3(-0.28,0.48,0.09),0.033,air_ray)
				+ bubble(vec3(-0.22,0.55,0.06),0.016,air_ray)
				+ bubble(vec3(0.34,0.35,-0.07),0.022,air_ray)
				+ bubble(vec3(0.08,-0.46,0.06),0.019,air_ray);
		ALBEDO = body * 0.40;
		EMISSION = max(vec3(0.0), body * 0.78 + reflected + close_up * air + mint * flash * 0.42);
		ROUGHNESS = 0.13;
	}
}
