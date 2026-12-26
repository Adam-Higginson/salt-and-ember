shader_type spatial;

varying vec3 timber;
varying float across_deck;

float hash_at(vec2 cell) {
	vec3 v = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float mottling(vec2 p) {
	vec2 cell = floor(p);
	vec2 d = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash_at(cell), hash_at(cell + vec2(1, 0)), d.x),
			mix(hash_at(cell + vec2(0, 1)), hash_at(cell + vec2(1, 1)), d.x), d.y);
}

void vertex() {
	timber = VERTEX;
	across_deck = abs(NORMAL.y);
}

void fragment() {
	vec3 base = COLOR.rgb;
	vec3 p = timber;
	// Across the seats the grain runs from port to starboard.
	bool seat = p.y > 0.44 && p.y < 0.534 && abs(p.x) < 0.71 && base.r > base.b;
	bool upright = (p.y > 0.78 && p.z > 2.1) || p.z < -2.61;
	bool canvas = abs(p.x) < 0.35 && abs(p.z) < 0.18 && p.y > 0.53;
	vec2 plank = seat ? p.xz : vec2(p.z, p.y + 0.21 * abs(p.x));
	if (upright) {
		plank = vec2(p.y, p.x + p.z);
	} else if (across_deck > 0.92 && !seat && p.y < 0.44) {
		plank = p.zx;
	}
	float broad = mottling(plank * vec2(3.8, 21.0));
	plank.y += 0.013 * broad + 0.008 * sin(5.0 * plank.x);
	float streak = mottling(plank * vec2(8.0, 132.0));
	float fleck = mottling(plank * vec2(63.0, 185.0));
	float wear = 0.42 * broad + 0.38 * streak + 0.2 * fleck;
	vec3 grain = mix(vec3(0.16, 0.073, 0.036), vec3(0.68, 0.46, 0.25), wear);
	if (canvas || (p.y > 0.71 && base.g > 0.22)) {
		streak = 0.52;
	} else if (base.b > base.r && p.y < 0.78) {
		float tide = 1.0 - smoothstep(0.08, 0.32, p.y + 0.095 * broad);
		base = mix(base, vec3(0.076, 0.17, 0.16), tide);
		base = mix(base, vec3(0.21, 0.34, 0.37), smoothstep(0.58, 0.73, wear));
		base = mix(base, grain, smoothstep(0.715, 0.79, wear));
	} else if (base.r > base.g * 1.5) {
		base = mix(base, grain, 0.35);
		base = mix(base, vec3(0.58, 0.43, 0.29), smoothstep(0.58, 0.78, wear));
	}
	ALBEDO = base * (0.69 + 0.41 * streak + 0.21 * broad);
	ROUGHNESS = 0.89;
}
