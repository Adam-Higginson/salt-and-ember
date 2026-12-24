// The mask's breaks, in the order they open: where each starts and its bearing;
// its curve, length and width; and how broken the mask is when it begins.
const vec3 ROOT[7] = {
	vec3(0.105, 0.08, 1.25), vec3(0.1, 0.075, 2.72), vec3(0.098, -0.085, -1.82),
	vec3(-0.04, 0.142, 1.95), vec3(-0.12, -0.09, -2.25), vec3(0.075, -0.19, -0.65),
	vec3(0.125, 0.01, 0.2)
};
const vec3 SHAPE[7] = {
	vec3(0.8, 0.27, 0.0055), vec3(0.75, 0.43, 0.0065), vec3(-0.9, 0.31, 0.0075),
	vec3(-1.2, 0.15, 0.0022), vec3(1.1, 0.17, 0.0045), vec3(1.4, 0.13, 0.002),
	vec3(1.6, 0.13, 0.0018)
};
const float BEGIN[7] = {-0.04, 0.12, 0.34, 0.4, 0.55, 0.6, 0.5};


// At a place on the mask's front, broken this far: how split it is, how deep inside the split,
// and whether it's gone altogether. The mask and the face below the water share it; the face
// is seen from further off, so its breaks gape `wide` times as far.
vec3 breaks(vec2 p, float broken, sampler2D noise, float grain, float wide) {
	float split = 0.0;
	float inside = 0.0;
	float bend = texture(noise, p * 1.1 + 0.31).r - 0.5;
	for (int i = 0; i < 7; i++) {
		float grown = clamp((broken - BEGIN[i]) / 0.3, 0.0, 1.0);
		vec2 from = p - ROOT[i].xy;
		vec2 along = vec2(cos(ROOT[i].z), sin(ROOT[i].z));
		float far = dot(from, along);
		float reach = SHAPE[i].y * grown;
		if (grown <= 0.0 || far < 0.0 || far > reach) {
			continue;
		}
		// Along the break only: bent across it too, it would curl into islands.
		float wander = texture(noise, vec2(far * 0.8, 0.137 * float(i) + 0.07)).r - 0.5;
		wander += 0.22 * (texture(noise, vec2(far * 4.3, 0.21 * float(i))).r - 0.5);
		float off = abs(dot(from, vec2(-along.y, along.x)) - SHAPE[i].x * far * far
				+ wander * 0.11 * smoothstep(0.0, 0.08, far));
		float width = SHAPE[i].z * grown * (1.0 - 0.85 * far / reach) * (0.6 + 0.8 * grain) * wide;
		// A wide one narrows to nothing where it starts, too.
		width *= mix(1.0, smoothstep(0.0, 0.06, far), step(1.01, wide));
		split = max(split, 1.0 - smoothstep(width, width + 0.0016 * wide, off));
		inside = max(inside, 1.0 - smoothstep(width * 0.1, width * 0.42, off));
	}
	// Nearly done, a piece of the brow is gone and there is nothing behind it.
	vec2 gap = (p - vec2(0.158, 0.135)) * mat2(vec2(0.88, 0.47), vec2(-0.47, 0.88));
	float hole = max(abs(gap.x) * 1.25 + gap.y * 0.45, abs(gap.y)) + bend * 0.035;
	float lost = (1.0 - smoothstep(0.0, 0.003, hole - 0.068 * step(0.68, broken))) * step(0.68, broken);
	return vec3(split, inside, lost);
}
