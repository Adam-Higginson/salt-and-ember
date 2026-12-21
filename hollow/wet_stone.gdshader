shader_type spatial;

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 local;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	local = VERTEX;
}

void fragment() {
	vec2 uv = world.xz;
	float pool = texture(stone, uv * 0.038).r;
	float grain = texture(stone, uv * 0.51).r;
	float grit = texture(stone, uv * 2.1).r;
	float wet = smoothstep(0.45, 0.62, pool + grain * 0.13);
	vec2 edge = vec2(0.455, 0.31) - abs(local.xz);
	float joint = smoothstep(0.0, 0.05, min(edge.x, edge.y) - grit * 0.017);
	vec3 slate = mix(vec3(0.025, 0.025, 0.047), vec3(0.138, 0.135, 0.17), grain);
	ALBEDO = slate * (0.55 + grit) * (0.42 + 0.58 * joint) * (1.0 - wet * 0.35);
	ROUGHNESS = mix(0.82, 0.19, wet * joint);
	NORMAL_MAP = vec3(0.5 + (grit - 0.5) * 0.23, 0.5 + (grain - 0.5) * 0.27, 1.0);
}
