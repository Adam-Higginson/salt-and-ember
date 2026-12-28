// Put on the end of the island's own ground shader for the reef (#1143; ReefWaters does it), so
// what is under the sea is stone in beds with dark sides, brushed like everything else. Above the
// water nothing changes. It reads p, w_normal and noise_texture from the shader it joins.
{
	float under_sea = 1.0 - smoothstep(-1.4, -0.4, p.y);
	float patches = texture(noise_texture, (p.xz + p.yy * vec2(0.7, -0.4)) * 0.021).r;
	float strokes = texture(noise_texture, (p.xz + p.yy * vec2(0.5, 0.9)) * 0.075).r;
	float cut = under_sea * (1.0 - smoothstep(0.62, 0.90, w_normal.y));
	// A wall is seen from its side, so its marks are laid on by height as well as along it.
	vec2 along = vec2((p.x + p.z) * 0.7, p.y);
	float worn = texture(noise_texture, along * vec2(0.035, 0.09)).r;
	float daubs = texture(noise_texture, along * vec2(0.11, 0.17) + 0.37).r;
	// Beds of stone, thick and thin, never level, their edges worn right away in places.
	float layer = p.y / 2.1 + 0.30 * sin(p.x * 0.31 + p.z * 0.17) + 0.22 * sin(p.z * 0.53 - p.x * 0.24 + 1.3)
			+ (worn - 0.5) * 1.1 + 0.25 * sin(p.y * 1.7);
	float in_bed = fract(layer);
	float bed = fract(sin(floor(layer) * 12.9898) * 43758.5453);
	float line = smoothstep(0.0, 0.05 + 0.22 * daubs, in_bed) * (1.0 - 0.4 * smoothstep(0.80, 1.0, in_bed));
	line = mix(1.0, line, smoothstep(0.40, 0.62, worn + (daubs - 0.5) * 0.5));
	ALBEDO *= 1.0 + under_sea * ((patches - 0.5) * 0.40 + (strokes - 0.5) * 0.30);
	ALBEDO *= mix(1.0, (0.82 + 0.36 * bed) * mix(0.55, 1.0, line), cut);
	ALBEDO *= mix(vec3(1.0), vec3(0.70, 0.78, 0.90), cut);
	// Turf, then plum crusts, in daubs with edges, where the light still reaches the walls.
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.62, 0.72, 0.52), cut * smoothstep(0.50, 0.56, patches + (daubs - 0.5) * 0.4) * 0.8);
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.55, 0.74, 0.92), cut * smoothstep(0.55, 0.61, strokes + (daubs - 0.5) * 0.5) * 0.85);
	// Sand the last waves ran over is dark and shines.
	if (p.y > -0.6 && p.y < 1.6) {
		float ragged = (texture(noise_texture, p.xz * 0.09).r - 0.5) * 0.10;
		float wet = (1.0 - smoothstep(-0.05, 0.05, p.y + ragged - surf_wets(p.xz))) * smoothstep(0.75, 0.92, w_normal.y);
		ALBEDO *= mix(vec3(1.0), vec3(0.60, 0.56, 0.56), wet);
		ROUGHNESS = mix(ROUGHNESS, 0.22, wet);
		SPECULAR = mix(SPECULAR, 0.5, wet);
	}
}
