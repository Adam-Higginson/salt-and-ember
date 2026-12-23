shader_type spatial;
uniform int finish = 0;
uniform float erosion = 0.0;
uniform float floor_y = 0.0;
uniform float drained = 0.0;
// How far the mask has broken. It is the only sign of how the fight is going.
uniform float crack : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_pos;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
varying vec3 local_pos;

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

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = local_pos.xy;
	float rim = pow(1.0 - max(0., dot(NORMAL, VIEW)), 2.0);
	float grain = texture(field, p * 6.0).r;
	float fleck = texture(field, p * 1.4).r;
	float wear = smoothstep(0.58, 0.8, 0.55 * fleck + grain * 0.45);
	if (finish == 1) {
		// Follow the brow down to one socket, with a finer branching fracture.
		float jitter = 0.018 * (texture(field, vec2(p.y * 1.6, 0.4)).r - 0.5);
		float fault = p.x - 0.105 + 0.37 * (p.y - 0.08) + jitter + 0.004 * (grain - 0.5);
		float branch = abs(fault - (p.y - 0.19) * 0.81);
		float line = 1.0 - smoothstep(0.0009, 0.0038, abs(fault));
		line *= smoothstep(0.02, 0.08, p.y);
		line += (1.0 - smoothstep(0.0, 0.002, branch)) * smoothstep(0.19, 0.24, p.y);
		float socket = abs(abs(p.x) - 0.094 - p.y * 0.27);
		float stain = (1.0 - smoothstep(0.02, 0.068, socket)) * (1.0 - smoothstep(0.09, 0.18, abs(p.y)));
		vec3 ivory = vec3(0.72, 0.56, 0.39) * (0.68 + grain * 0.45);
		ALBEDO = mix(ivory, vec3(0.142, 0.072, 0.046), clamp(wear + rim + stain * 0.7, 0.0, 1.0));
		// Each cut drives these further: three long breaks, then hairlines off them.
		float split = 0.0;
		float inside = 0.0;
		float bend = texture(field, p * 1.1 + 0.31).r - 0.5;
		for (int i = 0; i < 7; i++) {
			float grown = clamp((crack - BEGIN[i]) / 0.3, 0.0, 1.0);
			vec2 from = p - ROOT[i].xy;
			vec2 along = vec2(cos(ROOT[i].z), sin(ROOT[i].z));
			float far = dot(from, along);
			float reach = SHAPE[i].y * grown;
			if (grown <= 0.0 || far < 0.0 || far > reach) {
				continue;
			}
			// Along the break only: bent across it too, it would curl into islands.
			float wander = texture(field, vec2(far * 0.8, 0.137 * float(i) + 0.07)).r - 0.5;
			wander += 0.22 * (texture(field, vec2(far * 4.3, 0.21 * float(i))).r - 0.5);
			float off = abs(dot(from, vec2(-along.y, along.x)) - SHAPE[i].x * far * far
					+ wander * 0.11 * smoothstep(0.0, 0.08, far));
			float width = SHAPE[i].z * grown * (1.0 - 0.85 * far / reach) * (0.6 + 0.8 * grain);
			split = max(split, 1.0 - smoothstep(width, width + 0.0016, off));
			inside = max(inside, 1.0 - smoothstep(width * 0.1, width * 0.42, off));
		}
		// Nearly done, a piece of the brow is gone and there is nothing behind it.
		vec2 gap = (p - vec2(0.158, 0.135)) * mat2(vec2(0.88, 0.47), vec2(-0.47, 0.88));
		float hole = max(abs(gap.x) * 1.25 + gap.y * 0.45, abs(gap.y)) + bend * 0.035;
		float lost = 1.0 - smoothstep(0.0, 0.003, hole - 0.068 * step(0.68, crack));
		lost *= step(0.68, crack);
		line = max(line, split);
		ALBEDO *= 1.0 - 0.97 * clamp(line, 0., 1.);
		ALBEDO = mix(ALBEDO, vec3(0.0001), lost);
		SPECULAR = 0.5 * (1.0 - lost);
		// Something sickly seeps from deep in the breaks, most of it by the eyes.
		float eyes = min(length(p - vec2(0.105, 0.0)), length(p + vec2(0.115, 0.05)));
		float seep = smoothstep(0.42, 0.62, fleck) * 0.6 + 0.6 * (1.0 - smoothstep(0.05, 0.2, eyes));
		EMISSION = vec3(0.078, 0.147, 0.133) * inside * seep * (1.0 - lost)
				* smoothstep(0.45, 0.95, crack) * 1.5;
		// Drained, the lamps cannot warm it: it keeps a cold light of its own.
		float grey = dot(ALBEDO, vec3(0.3, 0.5, 0.2));
		ALBEDO = mix(ALBEDO, vec3(0.55, 0.6, 0.64) * grey, drained);
		EMISSION += vec3(0.48, 0.55, 0.6) * grey * 0.34 * drained;
	} else if (finish == 2) {
		ALBEDO = vec3(0.0001);
		SPECULAR = 0.0;
	} else {
		vec2 uv = vec2(p.x + local_pos.z * 0.36, p.y * 0.18);
		uv.x += 0.09 * sin(p.y * 3.0 + TIME) + 0.19 * texture(field, uv).r;
		float stria = texture(field, uv * 2.4 + vec2(0., TIME * 0.08)).r;
		vec3 tide = mix(vec3(0.004, 0.006, 0.018), vec3(0.064, 0.084, 0.18), smoothstep(0.32, 0.79, stria));
		if (finish == 3) {
			tide = mix(vec3(0.115, 0.068, 0.055), vec3(0.46, 0.35, 0.29), stria) * (1.0 - wear * 0.66);
		}
		ALBEDO = tide + rim * vec3(0.06, 0.078, 0.14);
	}
	ROUGHNESS = 0.76;
	if (erosion > 0.0) {
		// One continuous front across separate bones. The mask erodes in its own space.
		bool shell = finish == 1 || finish == 2;
		vec3 q = shell ? local_pos : world_pos;
		float height = shell ? (0.5 + q.y * 1.4) : (q.y - floor_y) * 0.55;
		vec2 plane = q.xy + q.z * vec2(0.37, 0.51);
		float turbulent = texture(field, plane * 0.55).r * 0.72 + texture(field, plane * 2.7).r * 0.28;
		float left = 0.28 + turbulent * 0.42 + 0.25 * (1.0 - clamp(height, 0.0, 1.0)) - erosion;
		if (left < 0.0) {
			discard;
		}
		float edge = 1.0 - smoothstep(0., 0.075, left);
		ALBEDO = mix(ALBEDO, vec3(0.012, 0.017, 0.053), edge);
		EMISSION = vec3(0.14, 0.26, 0.44) * edge * edge;
	}
}
