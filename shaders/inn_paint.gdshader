// The Needle & Net's insides (#1154): painted_prop's strokes from three sides, in limewash, oak
// and slate of their own, then what years of people have done to them. Smoke has browned the
// ceiling end of the walls and climbs the hood, boots have polished the flags along the ways
// people walk, wet mugs have left rings, and the coals breathe.
shader_type spatial;

uniform sampler2D strokes : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// How those strokes stand up: the slope across and down the picture.
uniform sampler2D raised : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D blotches : repeat_enable, filter_linear_mipmap;
// 0 as it comes, 1 wood, 2 limewash, 3 flags, 4 hearth stone, 5 coals, 6 burning logs.
uniform int stuff = 0;
uniform float repeats = 1.2;
uniform float strength : hint_range(0.0, 1.5) = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
// How deep the strokes look when light rakes across them.
uniform float relief = 0.004;
// Where the inn stands, and how brightly its fire burns.
uniform vec3 inn = vec3(0.0);
uniform float burning = 1.0;

varying vec3 part;
varying vec3 at;
varying vec3 out_from;

float blotch(vec2 p) {
	return texture(blotches, p).r;
}

float beside(vec2 p, vec2 a, vec2 b) {
	vec2 way = b - a;
	return distance(p, a + way * clamp(dot(p - a, way) / dot(way, way), 0.0, 1.0));
}

// 1 where feet go: in at the door, along the bar to the stairs, and over to the fire.
float trodden(vec2 p) {
	float d = beside(p, vec2(2.45, 0.2), vec2(1.3, 1.7));
	d = min(d, beside(p, vec2(1.3, 1.7), vec2(1.1, 4.4)));
	d = min(d, beside(p, vec2(1.1, 4.4), vec2(1.1, 5.7)));
	d = min(d, beside(p, vec2(1.3, 1.7), vec2(-0.6, 2.4)));
	d = min(d, beside(p, vec2(-0.6, 2.4), vec2(-2.5, 2.1)));
	d = min(d, beside(p, vec2(1.1, 4.4), vec2(2.9, 4.4)));
	return 1.0 - smoothstep(0.15, 0.75, d);
}

// A mug's ring now and then, in cells half a hand wider than a mug.
float ring(vec2 p) {
	vec2 cell = floor(p / 0.21);
	vec3 luck = fract(sin(vec3(dot(cell, vec2(12.7, 78.2)), dot(cell, vec2(39.3, 11.1)),
			dot(cell, vec2(73.2, 52.3)))) * 43758.55);
	vec2 mid = (cell + 0.5 + (luck.xy - 0.5) * 0.5) * 0.21;
	float r = distance(p, mid);
	float broken = smoothstep(0.3, 0.6, blotch(p * 2.3 + luck.xy));
	return step(0.55, luck.z) * broken * smoothstep(0.006, 0.002, abs(r - 0.043));
}

// The strokes at [p], seen from the three sides.
vec3 laid(vec3 p, vec3 share, vec3 across, vec3 up) {
	return textureGrad(strokes, p.yz, across.yz, up.yz).rgb * share.x
			+ textureGrad(strokes, p.xz, across.xz, up.xz).rgb * share.y
			+ textureGrad(strokes, p.xy, across.xy, up.xy).rgb * share.z;
}

// The way uphill at [p], in the part's own space.
vec3 uphill(vec3 p, vec3 share, vec3 across, vec3 up) {
	vec2 a = textureGrad(raised, p.yz, across.yz, up.yz).rg - 0.5;
	vec2 b = textureGrad(raised, p.xz, across.xz, up.xz).rg - 0.5;
	vec2 c = textureGrad(raised, p.xy, across.xy, up.xy).rg - 0.5;
	return vec3(0.0, a) * share.x + vec3(b.x, 0.0, b.y) * share.y + vec3(c, 0.0) * share.z;
}

void vertex() {
	part = vec3(UV, UV2.x);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - inn;
	out_from = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 across = dFdx(part);
	vec3 up = dFdy(part);
	vec3 facing = abs(cross(across, up));
	vec3 share = pow(facing / max(facing.x + facing.y + facing.z, 1e-12), vec3(5.0));
	share /= max(share.x + share.y + share.z, 1e-5);
	vec3 p = part * repeats;
	vec3 paint = laid(p, share, across * repeats, up * repeats);
	float light = dot(paint, vec3(0.3, 0.6, 0.1)) * 2.0;
	// Teal boards are painted oak: the grain is felt through the paint, not seen in its brown.
	float teal = stuff == 1 ? smoothstep(1.2, 1.6, COLOR.b / max(COLOR.r, 0.01)) : 0.0;
	paint = mix(paint, vec3(mix(1.0, light, 0.55) * 0.5), teal);
	vec3 colour = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.0), paint * 2.0, strength);
	float rough = roughness + (1.0 - light) * 0.12;
	vec3 glow = vec3(0.0);
	float soft = blotch(at.xz * 0.31 + at.y * vec2(0.27, 0.19));
	float fine = blotch(at.zx * 1.1 + at.y * vec2(0.9, -0.7));
	bool below = at.y < 2.9;

	if (stuff == 1) {
		// Old polish: warmer and darker in the grain, rubbed pale in patches.
		colour *= mix(vec3(0.8, 0.74, 0.7), vec3(1.14, 1.12, 1.08), soft);
		colour *= mix(vec3(1.0), vec3(1.32, 1.4, 1.36), teal);
		float flat_top = smoothstep(0.9, 0.97, out_from.y);
		float bar_or_table = flat_top * (step(0.72, at.y) * step(at.y, 0.765)
				+ step(0.94, at.y) * step(at.y, 0.96));
		colour *= 1.0 - 0.4 * ring(at.xz) * bar_or_table;
		rough = mix(rough, 0.5, bar_or_table * (0.4 + 0.6 * soft));
		// The boards and beams overhead keep the smoke, and the dusk.
		colour *= mix(1.0, 0.74, smoothstep(2.1, 2.4, at.y) * (below ? 1.0 : 0.0));
		// Boots have kicked the feet of everything dark.
		colour *= mix(0.62 + 0.2 * fine, 1.0, smoothstep(0.0, 0.22, at.y));
	} else if (stuff == 2) {
		// Newer limewash over older, in cream and straw.
		colour *= mix(vec3(0.9, 0.86, 0.82), vec3(1.05, 1.03, 0.99), smoothstep(0.3, 0.62, soft));
		if (below) {
			float smoke = smoothstep(1.75, 2.8, at.y + (soft - 0.5) * 0.9) * 0.34;
			float plume = exp(-pow((at.z - 2.02) / (0.42 + 0.22 * fine), 2.0))
					* smoothstep(-2.4, -3.1, at.x) * smoothstep(1.55, 1.8, at.y)
					* (1.0 - 0.45 * smoothstep(1.9, 2.9, at.y));
			smoke = max(smoke, plume * (0.45 + 0.5 * fine));
			colour *= mix(vec3(1.0), vec3(0.42, 0.32, 0.26), smoke);
			float splashed = 1.0 - smoothstep(0.1, 0.62, at.y + (fine - 0.5) * 0.6);
			colour *= mix(vec3(1.0), vec3(0.66, 0.57, 0.52), splashed * 0.7);
		}
	} else if (stuff == 3) {
		float walked = trodden(at.xz) * (0.55 + 0.45 * fine);
		colour *= mix(vec3(0.72, 0.74, 0.88), vec3(1.08, 1.07, 1.1), walked);
		rough = mix(rough, 0.42, walked * 0.8);
		// Ash and cinders tread out from the hearth.
		float ash = (1.0 - smoothstep(0.2, 1.1, distance(at.xz, vec2(-2.7, 2.02))))
				* smoothstep(0.42, 0.62, fine);
		colour = mix(colour, vec3(0.2, 0.18, 0.18), ash * 0.5);
	} else if (stuff == 4) {
		// Blackened towards the fire's mouth.
		float mouth = 1.0 - smoothstep(0.36, 0.72, abs(at.z - 2.02) + (fine - 0.5) * 0.22);
		mouth *= smoothstep(-2.95, -3.2, at.x);
		colour *= mix(vec3(1.0), vec3(0.2, 0.15, 0.14), mouth * 0.88 * step(0.0, -at.x));
		colour *= mix(vec3(0.86, 0.8, 0.77), vec3(1.05), soft);
	} else if (stuff == 5) {
		// Coals: black crust, cracked, and the heat in the cracks swelling as the draught breathes.
		float breath = blotch(at.xz * 2.1 + vec2(TIME * 0.075, -TIME * 0.055));
		float heat = smoothstep(0.28, 0.7, breath + 0.13 * sin(TIME * 1.1 + at.z * 9.0));
		float seam = abs(blotch(at.zy * 3.1 + at.x * vec2(2.4, 1.6)) - 0.5);
		float crack = 1.0 - smoothstep(0.004, 0.022 + 0.05 * heat, seam);
		glow = mix(vec3(0.3, 0.018, 0.002), vec3(1.6, 0.27, 0.022), heat) * crack;
		// What is under it, in the heart of the fire, glows dully all over.
		glow += vec3(0.42, 0.05, 0.004) * heat * smoothstep(0.5, -0.6, out_from.y);
		glow *= burning;
		colour = mix(vec3(0.045, 0.036, 0.036), vec3(0.12, 0.1, 0.1),
				smoothstep(0.5, 0.95, out_from.y) * smoothstep(0.42, 0.6, fine));
	} else if (stuff == 6) {
		// Logs: ash on top, fire in the cracks underneath.
		float breath = blotch(at.zy * 1.7 + vec2(TIME * 0.027, TIME * 0.041));
		float crack = 1.0 - smoothstep(0.42, 0.86, light);
		float under = smoothstep(0.7, -0.5, out_from.y + (fine - 0.5) * 0.8);
		float scales = smoothstep(0.5, 0.66, blotch(at.zx * 3.7 + at.y * 2.0));
		glow = vec3(1.9, 0.34, 0.03) * burning * under
				* (crack * 1.3 + scales * 0.45) * smoothstep(0.25, 0.75, breath);
		float ash = smoothstep(0.2, 0.8, out_from.y) * smoothstep(0.44, 0.6, fine);
		colour = mix(colour * 0.75, vec3(0.42, 0.39, 0.38) * light, ash * 0.75);
	}

	// Raked light catches the strokes: the paint's own light and dark, as height.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	// 1024 dots to a repeat, and a quarter of the slope is what the picture holds.
	vec3 climb = uphill(p, share, across * repeats, up * repeats) * 256.0 * repeats;
	float near = 1.0 - smoothstep(2.0, 6.0, length(VERTEX));
	vec3 slope = sign(det) * (dot(climb, across) * r1 + dot(climb, up) * r2) * relief * near;
	NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - slope);

	ALBEDO = colour;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.35;
	EMISSION = glow;
}
