shader_type spatial;

// The mill bridge's old timber and stone. COLOR is the bare surface. UV2 says how much
// paint (x) and moss (y) clings there (add 2 to x for boat paint, 4 for the caps' green), and the grain decides where it lets go, so paint
// peels along the wood. UV.x is below 0 where there is no grain, and 5 or over on planks
// that feet have worn. The grain atlas packs normal XY in red and green, value in blue.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 old_paint : source_color = vec3(0.47, 0.17, 0.12);
uniform vec3 boat_paint : source_color = vec3(0.16, 0.41, 0.43);
uniform vec3 cap_paint : source_color = vec3(0.17, 0.34, 0.29);
uniform vec3 moss_dark : source_color = vec3(0.21, 0.25, 0.09);
uniform vec3 moss_light : source_color = vec3(0.40, 0.42, 0.15);

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 wood = texture(grain, UV).rgb;
	float timber = step(0.0, UV.x);
	float worn = step(5.0, UV.x) * (1.0 - smoothstep(0.12, 0.73, abs(spot.z)));
	float cut = (wood.b - 0.53) * timber;
	vec3 albedo = COLOR.rgb * mix(vec3(1.0), vec3(1.25, 1.27, 1.30), worn);
	albedo *= 1.0 + cut * (1.35 - 0.4 * worn);

	// Broad flecks, long with the grain, broken up by the grain itself.
	float fleck = texture(grain, UV * vec2(0.61, 0.43) + 0.31).b - 0.53;
	float kind = floor(UV2.x * 0.5 + 0.01);
	float hold = UV2.x - kind * 2.0 - 0.5 + fleck * 1.1 + cut * 0.9;
	float paint = smoothstep(0.0, 0.07, hold) * timber;
	vec3 coat = mix(mix(old_paint, boat_paint, min(kind, 1.0)), cap_paint, step(1.5, kind));
	coat *= 0.92 + 0.5 * cut + 0.25 * fleck;
	// A dark line where the coat is lifting.
	albedo = mix(albedo, coat, paint);
	albedo *= 1.0 - 0.28 * smoothstep(-0.07, 0.0, hold) * (1.0 - paint) * timber;

	vec2 tuft = spot.xz * 1.9 + spot.y * vec2(1.3, 0.8);
	float clump = texture(grain, tuft).b + texture(grain, tuft.yx * 2.7).b - 1.06;
	float moss = smoothstep(0.0, 0.16, UV2.y - 0.42 + clump * 0.6 - cut * 0.25);
	albedo = mix(albedo, mix(moss_dark, moss_light, clamp(0.45 + clump * 1.6, 0.0, 1.0)), moss);

	ALBEDO = albedo;
	NORMAL_MAP = vec3(wood.rg, 1.0);
	NORMAL_MAP_DEPTH = timber * (0.85 - 0.3 * worn) * (1.0 - 0.6 * max(paint, moss));
	ROUGHNESS = clamp(0.9 - 0.15 * worn - 0.12 * paint + 0.1 * moss, 0.6, 1.0);
	SPECULAR = 0.18;
}
