// Put on the end of the island's own ground shader for the reef (#1143; ReefWaters does it), so
// what is under the sea is stone in beds with dark sides, brushed like everything else. Above the
// water nothing changes. It reads p, w_normal and noise_texture from the shader it joins.
{
	float under_sea = 1.0 - smoothstep(-1.4, -0.4, p.y);
	float patches = texture(noise_texture, (p.xz + p.yy * vec2(0.7, -0.4)) * 0.021).r;
	float strokes = texture(noise_texture, (p.xz + p.yy * vec2(0.5, 0.9)) * 0.075).r;
	float cut = under_sea * (1.0 - smoothstep(0.62, 0.90, w_normal.y));
	// Beds a metre and a half thick, never quite level, each with a dark line under it.
	float layer = p.y / 1.5 + 0.22 * sin(p.x * 0.31 + p.z * 0.17) + 0.16 * sin(p.z * 0.53 - p.x * 0.24 + 1.3)
			+ dot(p.xz, vec2(0.035, -0.025));
	float in_bed = fract(layer);
	float bed = fract(sin(floor(layer) * 12.9898) * 43758.5453);
	float line = smoothstep(0.0, 0.10, in_bed) * (1.0 - 0.6 * smoothstep(0.90, 1.0, in_bed));
	ALBEDO *= 1.0 + under_sea * ((patches - 0.5) * 0.30 + (strokes - 0.5) * 0.20);
	ALBEDO *= mix(1.0, (0.80 + 0.40 * bed) * mix(0.55, 1.0, line), cut);
	ALBEDO *= mix(vec3(1.0), vec3(0.70, 0.78, 0.90), cut);
	// Pink and plum crusts where the light still reaches the walls.
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.35, 0.86, 0.95), cut * smoothstep(0.52, 0.70, strokes) * 0.7);
}
