shader_type spatial;
uniform int finish = 0;
uniform float erosion = 0.0;
uniform float floor_y = 0.0;
varying vec3 world_pos;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
varying vec3 local_pos;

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
		ALBEDO *= 1.0 - 0.96 * clamp(line, 0., 1.);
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
