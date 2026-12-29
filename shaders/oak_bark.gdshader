// The bay's old oaks (#1154): a bought tree's own painting with its cracks inked in, its ridges
// caught by the light, and moss lying along the top of whatever leans. The tree's painted leaves
// are left as they are, with the sun coming through them.
shader_type spatial;
render_mode diffuse_burley, cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 ink : source_color = vec3(0.13, 0.06, 0.07);
uniform vec3 lit : source_color = vec3(0.72, 0.45, 0.27);
uniform vec3 moss_dark : source_color = vec3(0.13, 0.2, 0.05);
uniform vec3 moss_light : source_color = vec3(0.4, 0.44, 0.1);
uniform vec3 glow : source_color = vec3(0.4, 0.38, 0.1);
/// How strongly the cracks are drawn, and how much of the wood is mossy.
uniform float inking : hint_range(0.0, 1.0) = 0.7;
uniform float mossy : hint_range(0.0, 1.0) = 0.6;

/// Evening sun painted on the side that faces [sunward], so it reaches wood the leaves shade.
uniform vec3 sunward = vec3(0.0, 0.0, 1.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.8, 0.5);
uniform float sunlit : hint_range(0.0, 2.0) = 0.0;

/// Our own oak (tools/props/bay_oak.py) has no painting to ink, so its bark is drawn here in long
/// plates. Its colour is red for how open to the light it is and green for its moss.
uniform bool drawn = false;
uniform bool close_moss = false;
uniform vec3 plate_dark : source_color = vec3(0.27, 0.21, 0.19);
uniform vec3 plate_light : source_color = vec3(0.5, 0.41, 0.33);

varying vec3 stands;
varying vec3 faces;

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Long plates of bark: x is how near the crack between two, y a number of the plate's own.
vec2 plates(vec2 at) {
	vec2 cell = floor(at);
	float first = 9.0;
	float second = 9.0;
	float own = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 near = cell + vec2(float(x), float(y));
			vec2 mid = near + vec2(hash(vec3(near, 3.0)), hash(vec3(near, 11.0))) * 0.85;
			float away = length(at - mid);
			if (away < first) {
				second = first;
				first = away;
				own = hash(vec3(near, 23.0));
			} else {
				second = min(second, away);
			}
		}
	}
	return vec2(second - first, own);
}

void vertex() {
	stands = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	faces = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 art = texture(albedo_texture, UV).rgb;
	vec3 around = textureLod(albedo_texture, UV, 5.0).rgb;
	float leaf = max(smoothstep(1.0, 1.12, art.g / max(art.r, 0.01)),
			smoothstep(2.2, 3.4, art.g / max(art.b, 0.01)));
	float grain = dot(art - around, vec3(0.333)) / max(dot(around, vec3(0.333)), 0.02);
	vec3 wood = art * tint;
	wood = mix(wood, ink, smoothstep(0.08, 0.34, -grain) * inking);
	wood = mix(wood, lit, smoothstep(0.12, 0.45, grain) * inking * 0.5);
	float dabs = noise(stands * 2.6) * 0.6 + noise(stands * 7.0) * 0.4;
	float settles = mossy;
	if (drawn) {
		leaf = 0.0;
		vec2 at = UV * vec2(3.4, 0.85)
				+ vec2(noise(stands * vec3(1.5, 0.6, 1.5)), noise(stands * 1.1 + 5.0)) * 1.3;
		vec2 plate = plates(at);
		vec2 chip = plates(at * vec2(1.9, 3.1) + 7.0);
		wood = mix(plate_dark, plate_light, plate.y * 0.55 + chip.y * 0.45) * tint;
		wood = mix(wood, wood * 0.75, 1.0 - smoothstep(0.02, 0.12, chip.x));
		// Cracks open and close along their length, so no plate is ringed like a tile.
		float open = smoothstep(0.3, 0.7, noise(stands * vec3(2.2, 0.9, 2.2) + 13.0));
		float crack = 1.0 - smoothstep(0.02, 0.08 + 0.16 * open, plate.x);
		wood = mix(wood, ink, crack * mix(0.35, 0.95, open) * inking);
		wood *= mix(0.55, 1.1, COLOR.r);
		settles = mossy + (COLOR.g - 0.5) * 0.3;
	}
	float top = normalize(faces).y;
	float cover = top * 0.6 + dabs * 0.5 + (settles - 0.6);
	float moss = smoothstep(0.52, 0.66, cover) * step(0.01, mossy);
	vec3 cushion = mix(moss_dark, moss_light, smoothstep(0.35, 0.7, dabs));
	if (close_moss) {
		// Break up broad patches into painted tufts. Fade small marks before they shimmer.
		float pixel = length(fwidth(stands));
		float detail = 1.0 - smoothstep(0.018, 0.065, pixel);
		float tufts = noise(stands * vec3(14.0, 24.0, 14.0));
		float fleck = noise(stands * vec3(43.0, 64.0, 43.0));
		float stroke = tufts * 0.68 + fleck * 0.32;
		float edge = cover + (stroke - 0.5) * 0.30;
		float pad = smoothstep(0.584, 0.606, edge);
		float value = dabs * 0.56 + stroke * 0.44;
		float tone = 0.16 + 0.38 * smoothstep(0.415, 0.45, value)
				+ 0.46 * smoothstep(0.55, 0.58, value);
		vec3 tuft = mix(moss_dark, moss_light, tone);
		tuft *= 0.78 + 0.22 * smoothstep(0.58, 0.65, edge);
		tuft += vec3(0.065, 0.055, 0.012) * smoothstep(0.67, 0.71, stroke);
		cushion = mix(cushion, tuft, detail);
		moss = mix(moss, pad * step(0.01, mossy), detail);
	}
	wood = mix(wood, cushion, moss * 0.92);
	ALBEDO = mix(wood, art, leaf);
	float caught = smoothstep(0.05, 0.6, dot(normalize(faces), normalize(sunward)) + (dabs - 0.5) * 0.7);
	EMISSION = wood * sun_color * caught * sunlit * (1.0 - leaf);
	BACKLIGHT = glow * leaf;
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
