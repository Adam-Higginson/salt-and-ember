shader_type spatial;
render_mode cull_disabled;

// The mill bridge's old paper lamps: dented, stained, sooty and torn. mill_bridge.gd sets
// [glow]. The dents and lean must match shaped() in tools/art/mill_bridge.py, which bends
// the bamboo hoops the same way.
uniform float glow = 1.0;
// 0 is the east lamp (torn), 1 the west one (patched).
instance uniform float west = 0.0;

varying vec3 at;

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	return mix(
			mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
					mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
					mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float dent(vec3 n, vec3 centre) {
	vec3 d = n - centre;
	return exp(-4.0 * dot(d, d));
}

// How far inside a tear: above 0 is a hole.
float tear(vec3 n, vec3 centre, vec2 size) {
	vec3 across = normalize(vec3(-centre.z, 0.0, centre.x));
	vec2 d = vec2(dot(n - centre, across), n.y - centre.y) / size;
	float ragged = (noise(n * 9.0) - 0.5) * 0.9 + (noise(n * 27.0) - 0.5) * 0.35;
	return (1.0 - length(d) + ragged) * step(0.0, dot(n.xz, centre.xz));
}

void vertex() {
	vec3 n = VERTEX / vec3(0.19, 0.255, 0.19);
	at = n;
	float squash = mix(0.20 * dent(n, vec3(0.35, 0.35, 0.85)) + 0.12 * dent(n, vec3(-0.6, -0.5, -0.6)),
			0.17 * dent(n, vec3(0.5, -0.45, 0.75)) + 0.10 * dent(n, vec3(-0.8, 0.3, 0.4)), west);
	// The paper has sunk in between the hoops, which are 0.038 apart.
	float sunk = pow(sin(3.14159 * VERTEX.y / 0.038), 2.0);
	VERTEX.xz *= 1.0 - squash - sunk * (0.03 + 0.05 * noise(n * 3.0 + west * 7.0));
	VERTEX.xz += mix(vec2(0.018, 0.012), vec2(-0.012, 0.016), west) * n.y;
}

void fragment() {
	vec3 n = at;
	float hole = mix(max(tear(n, vec3(-0.80, -0.22, 0.55), vec2(0.30, 0.20)),
			tear(n, vec3(0.93, 0.30, 0.20), vec2(0.13, 0.17))),
			tear(n, vec3(0.62, -0.62, -0.45), vec2(0.17, 0.11)), west);
	if (hole > 0.0) {
		discard;
	}
	vec3 q = n * 2.3 + west * 11.0;
	float blot = noise(q) * 0.65 + noise(q * 2.7) * 0.35;
	// Damp has dried in blots, darkest at their rims.
	float stain = smoothstep(0.50, 0.58, blot);
	float rim = smoothstep(0.46, 0.53, blot) * (1.0 - smoothstep(0.53, 0.62, blot));
	float soot = smoothstep(0.30, 1.0, n.y + (noise(n * 5.0) - 0.5) * 0.6);
	float grime = smoothstep(-0.55, -1.0, n.y + (noise(n * 6.0 + 4.0) - 0.5) * 0.4);
	float crease = smoothstep(0.62, 0.80, noise(vec3(n.x * 13.0, n.y * 3.0, n.z * 13.0)));
	float fray = smoothstep(-0.28, 0.0, hole);
	float fibre = noise(n * vec3(40.0, 70.0, 40.0));

	// A scrap of sailcloth sewn over the west lamp's tear.
	vec3 mend = vec3(0.90, 0.02, -0.40);
	vec3 across = normalize(vec3(-mend.z, 0.0, mend.x));
	vec2 cloth = vec2(dot(n - mend, across), n.y - mend.y);
	cloth += vec2(cloth.y * 0.22, cloth.x * -0.10) + (noise(n * 5.0) - 0.5) * 0.12;
	vec2 off = abs(cloth) - vec2(0.40, 0.30);
	float inset = -max(off.x, off.y);
	float patched = west * step(0.0, dot(n, mend)) * smoothstep(0.0, 0.02, inset);
	float seam = patched * smoothstep(0.045, 0.06, inset) * (1.0 - smoothstep(0.075, 0.09, inset));
	float stitch = seam * step(0.45, fract((off.x > off.y ? cloth.y : cloth.x) * 9.0));
	float hem = patched * (1.0 - smoothstep(0.06, 0.11, inset));
	float weave = 0.86 + 0.14 * sin(cloth.x * 120.0) * sin(cloth.y * 120.0);

	vec3 paper = mix(vec3(0.62, 0.47, 0.27), vec3(0.36, 0.22, 0.10), stain * 0.6 + rim * 0.5);
	paper *= (1.0 - 0.75 * soot) * (1.0 - 0.5 * grime) * (1.0 - 0.25 * crease) * (0.88 + 0.24 * fibre);
	paper *= 1.0 - 0.45 * fray;

	float heat = exp(-2.2 * (n.y + 0.25) * (n.y + 0.25));
	float through = (0.30 + 0.70 * heat) * (1.0 - 0.45 * stain) * (1.0 - 0.45 * rim);
	through *= (1.0 - 0.80 * soot) * (1.0 - 0.55 * grime) * (1.0 - 0.30 * crease) * (0.9 + 0.2 * fibre);
	through *= 1.0 - 0.65 * fray;
	paper = mix(paper, vec3(0.42, 0.36, 0.26) * weave * (0.8 + 0.4 * blot), patched);
	paper = mix(paper, vec3(0.10, 0.05, 0.03), stitch);
	through *= mix(1.0, 0.42 * weave * (1.0 - 0.45 * hem), patched) * (1.0 - 0.7 * stitch);
	vec3 light = mix(vec3(1.0, 0.30, 0.06), vec3(1.0, 0.56, 0.19), clamp(through * 1.25, 0.0, 1.0));
	if (!FRONT_FACING) {
		// Seen through a tear, the lit inside.
		float rib = pow(sin(3.14159 * n.y * 0.255 / 0.038), 2.0);
		through = (0.25 + 0.75 * heat) * (0.55 + 0.45 * rib) * (0.7 + 0.6 * blot);
		light = vec3(1.0, 0.50, 0.14);
	}
	ALBEDO = FRONT_FACING ? paper : paper * 0.12;
	EMISSION = light * through * glow * 2.6;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
