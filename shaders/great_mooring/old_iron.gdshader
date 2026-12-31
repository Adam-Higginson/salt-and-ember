shader_type spatial;
// The island's own chain: matte flaking rust with moss where the damp sits.
// The model's paint only says how light each patch is. A link's split glows
// once something below has pulled on it.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec3 pit : source_color = vec3(0.095, 0.1, 0.12);
uniform vec3 rust : source_color = vec3(0.24, 0.215, 0.215);
uniform vec3 flake : source_color = vec3(0.47, 0.26, 0.15);
uniform vec3 moss : source_color = vec3(0.29, 0.36, 0.13);
uniform vec3 salt : source_color = vec3(0.66, 0.60, 0.52);
uniform vec3 ember : source_color = vec3(1.0, 0.56, 0.2);
// How worn the paint is, and how matt, for iron that has no painted model of its own.
uniform float wear : hint_range(0.0, 1.0) = 1.0;
uniform float rough : hint_range(0.0, 1.0) = 0.42;
// How far the rust has got: the chain is kept, the jaws are not.
uniform float eaten : hint_range(0.0, 1.0) = 0.0;
// 0 whole, 1 split and glowing. Only the link above the collar has one.
instance uniform float split : hint_range(0.0, 1.0) = 0.0;
// Warmth coming up the chain from below: 0 cold iron, 1 and over a link that is lit from within.
instance uniform float glow = 0.0;
// Different on every link, so no two wear the same paint.
instance uniform float seed = 0.0;

varying vec3 at;
varying vec3 facing;

float dab(vec2 p) {
	return texture(brush, p + seed * vec2(0.37, 0.61)).r;
}

// Paint pinned to the iron from three sides, so it never swims or stretches.
float wash(float scale) {
	vec3 w = pow(abs(facing), vec3(3.0));
	w /= w.x + w.y + w.z;
	return dab(at.zy * scale) * w.x + dab(at.xz * scale) * w.y + dab(at.xy * scale) * w.z;
}

void vertex() {
	vec3 metres = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
			length(MODEL_MATRIX[2].xyz));
	at = VERTEX * metres;
	facing = NORMAL;
}

void fragment() {
	float light = dot(texture(albedo_texture, UV).rgb, vec3(0.3, 0.59, 0.11));
	float broad = wash(0.03);
	float mid = wash(0.1);
	float fine = wash(0.34);
	float worn = smoothstep(0.02, 0.24, light * wear) * 0.42 * wear + broad * 0.4 + mid * 0.2 + 0.02;
	vec3 paint = mix(pit, rust, smoothstep(0.24, 0.66, worn));
	paint = mix(paint, flake, smoothstep(0.58, 0.86, worn + (fine - 0.5) * 0.18) * 0.22);
	// Rust eats inwards from the edges and runs down from every bolt.
	float bleed = smoothstep(0.42, 0.6, broad * 0.45 + mid * 0.35 + fine * 0.2 + 0.06 * light);
	paint = mix(paint, mix(flake * 0.62, flake * 1.15, fine), bleed * eaten);
	paint *= 0.72 + 0.56 * mid;

	// Moss sits on what faces the sky and creeps down the damp side.
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float damp = smoothstep(0.42, 0.95, up + (broad - 0.5) * 0.8 + (fine - 0.5) * 0.35);
	paint = mix(paint, moss * (0.62 + 0.8 * fine), damp * 0.15);
	float crust = smoothstep(0.66, 0.76, mid + (fine - 0.5) * 0.45) * smoothstep(0.3, -0.5, up);
	paint = mix(paint, salt, crust * 0.1);

	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ALBEDO = paint;
	ROUGHNESS = rough;
	METALLIC = 0.35 * (1.0 - smoothstep(0.42, 0.9, rough));
	SPECULAR = 0.4;

	if (glow > 0.001) {
		// Iron that is hot inside: a low even warmth, brightest where the link turns away. No
		// pattern in it, which would read as spots.
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		float breath = 0.9 + 0.1 * sin(TIME * TAU / 3.2 - at.y * 0.4 + seed * 6.0);
		EMISSION += mix(vec3(0.8, 0.1, 0.01), vec3(1.0, 0.3, 0.04), edge)
				* glow * breath * (0.03 + 0.05 * mid * mid + 0.85 * edge);
		ALBEDO *= 1.0 - 0.65 * clamp(glow, 0.0, 1.0);
	}

	if (split > 0.001) {
		// Drawn for a link nearly twice the size.
		vec3 spot = at * 1.77;
		// The model is thin along x and wide along z.
		float across = -spot.z;
		// One jagged line round the near bar, bright in the middle.
		float round_bar = across * 0.9 + 3.0;
		float jag = abs(fract(round_bar * 0.62) - 0.5) * 1.5
				+ abs(fract(round_bar * 1.9 + 0.3) - 0.5) * 0.34;
		float gap = abs(spot.y + 3.0 - jag - across * 0.25);
		// One bar only, closing to a point at either side of it.
		float along = clamp((across - 1.3) / 2.5, 0.0, 1.0);
		float taper = sin(along * PI) * step(1.3, across);
		float side = smoothstep(-0.2, 0.2, spot.x) * step(1.3, across);
		// Two short cracks run off the big one.
		float up_crack = abs(spot.y + 3.0 - jag - across * 0.25 - (across - 2.2) * 1.5);
		float low_crack = abs(spot.y + 3.0 - jag - across * 0.25 + (across - 2.6) * 1.7);
		float twigs = max((1.0 - smoothstep(0.0, 0.045, up_crack)) * smoothstep(2.9, 2.2, across) * step(2.2, across),
				(1.0 - smoothstep(0.0, 0.04, low_crack)) * smoothstep(3.2, 2.6, across) * step(2.6, across));
		float wide = 0.015 + (0.05 + 0.06 * fine) * taper;
		float line = max(1.0 - smoothstep(wide * 0.5, wide, gap), twigs * 0.8) * side * step(0.02, taper);
		float halo = exp(-gap * 2.2) * side * taper;
		float beat = 0.86 + 0.14 * sin(TIME * TAU / 1.6);
		ALBEDO = mix(ALBEDO, vec3(0.03, 0.01, 0.01), line * split);
		EMISSION += ember * split * beat * (line * 3.4 + halo * 0.7);
	}
}
