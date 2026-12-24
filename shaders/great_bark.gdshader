// The bark of the great trees (#902, tools/props/great_trees.py): long
// painted strokes running up the wood, moss where it settles, dark down among
// the roots. COLOR.r is how open to the light a place is, COLOR.g its moss.
shader_type spatial;
render_mode diffuse_burley;

uniform vec3 deep : source_color = vec3(0.16, 0.10, 0.11);
uniform vec3 bark : source_color = vec3(0.40, 0.27, 0.20);
uniform vec3 worn : source_color = vec3(0.60, 0.43, 0.29);
uniform vec3 moss_dark : source_color = vec3(0.16, 0.24, 0.10);
uniform vec3 moss_light : source_color = vec3(0.42, 0.47, 0.17);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = UV * vec2(2.2, 1.0);
	at.x += 0.5 * noise(UV * vec2(1.0, 1.6));
	float strokes = noise(at * vec2(3.0, 0.8)) * 0.6 + noise(at * vec2(7.0, 2.1) + 9.0) * 0.4;
	float cracks = smoothstep(0.30, 0.42, strokes);
	vec3 colour = mix(deep, bark, cracks);
	colour = mix(colour, worn, smoothstep(0.56, 0.74, strokes));
	float dabs = noise(UV * vec2(5.0, 4.0) + 31.0);
	float green = smoothstep(0.42, 0.62, COLOR.g + (dabs - 0.5) * 0.55);
	colour = mix(colour, mix(moss_dark, moss_light, smoothstep(0.35, 0.75, dabs)), green * 0.9);
	ALBEDO = colour * mix(0.45, 1.05, COLOR.r);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
