// The bay's slate boulders (#1154), whose broad faces are coloured in their corners
// (tools/props/bay_rock.py). This lays the brushwork over them, the same size on every boulder:
// dabs of light and dark, fine cracks, spots of lichen, and moss along the top.
shader_type spatial;
render_mode diffuse_burley;

uniform vec3 crack : source_color = vec3(0.2, 0.16, 0.19);
uniform vec3 lichen : source_color = vec3(0.62, 0.57, 0.47);
uniform vec3 moss_dark : source_color = vec3(0.16, 0.2, 0.06);
uniform vec3 moss_light : source_color = vec3(0.42, 0.42, 0.11);
uniform float mossy : hint_range(0.0, 1.0) = 0.0;

// Imported spring stones have no painted vertex colours.
uniform bool spring_stone = false;
uniform float waterline = 0.0;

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

void vertex() {
	stands = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	faces = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 wander = vec3(noise(stands * 2.3), noise(stands * 2.3 + 7.0), noise(stands * 2.3 + 15.0));
	vec3 at = stands + wander * 0.35;
	// Strokes run down the stone, each of one flat tone.
	float broad = noise(at * vec3(5.0, 2.2, 5.0));
	float fine = noise(at * vec3(17.0, 7.0, 17.0) + 3.0);
	float dab = floor((broad * 0.65 + fine * 0.35) * 5.0 + 0.5) / 5.0;
	float soft = mix(dab, broad, 0.35);
	vec3 base = spring_stone ? mix(vec3(0.084, 0.064, 0.060),
			vec3(0.21, 0.174, 0.128), wander.z) : COLOR.rgb;
	vec3 stone = base * mix(0.5, 1.25, soft);
	stone = mix(stone, stone * vec3(0.86, 0.96, 1.12), smoothstep(0.45, 0.7, wander.x));

	float split = abs(noise(at * vec3(2.6, 1.1, 2.6) + 21.0) - 0.5);
	float wide = max(fwidth(split), 0.004);
	stone = mix(stone, crack * 0.4, 0.75 * (1.0 - smoothstep(0.006, 0.006 + wide * 2.0, split)));

	float spots = noise(stands * 13.0 + 40.0) * smoothstep(0.5, 0.75, noise(stands * 1.7 + 9.0));
	stone = mix(stone, lichen * 0.5, 0.55 * smoothstep(0.52, 0.6, spots));

	float grown = faces.y * 0.75 + (broad - 0.5) * 0.7 + (fine - 0.5) * 0.25;
	vec3 moss = mix(moss_dark, moss_light, smoothstep(0.35, 0.7, fine));
	stone = mix(stone, moss, mossy * smoothstep(0.62, 0.72, grown));

	float wet = spring_stone ? 1.0 - smoothstep(0.02, 0.22,
			stands.y - waterline + (fine - 0.5) * 0.16) : 0.0;
	ALBEDO = stone * (1.0 - 0.48 * wet);
	ROUGHNESS = mix(0.92, 0.38, wet);
	SPECULAR = 0.25;
}
