// A boulder in the shrine wood (#902): warm dark stone in broad painted strokes, with moss
// lying wherever it faces up. Painted from where it stands, so it needs no picture or UVs.
shader_type spatial;
render_mode diffuse_burley;

uniform vec3 deep : source_color = vec3(0.27, 0.23, 0.25);
uniform vec3 stone : source_color = vec3(0.52, 0.45, 0.39);
uniform vec3 moss_dark : source_color = vec3(0.17, 0.26, 0.11);
uniform vec3 moss_light : source_color = vec3(0.46, 0.51, 0.18);

varying vec3 place;
varying vec3 out_;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 low = mix(vec4(hash(i), hash(i + vec3(0, 1, 0)), hash(i + vec3(0, 0, 1)), hash(i + vec3(0, 1, 1))),
			vec4(hash(i + vec3(1, 0, 0)), hash(i + vec3(1, 1, 0)), hash(i + vec3(1, 0, 1)),
			hash(i + vec3(1, 1, 1))), f.x);
	vec2 mid = mix(low.xz, low.yw, f.y);
	return mix(mid.x, mid.y, f.z);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_ = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float strokes = noise(place * vec3(0.9, 2.4, 0.9)) * 0.62 + noise(place * vec3(3.2, 6.5, 3.2)) * 0.38;
	vec3 colour = mix(deep, stone, smoothstep(0.32, 0.68, strokes));
	float dabs = noise(place * 4.0);
	float lying = smoothstep(0.25, 0.6, normalize(out_).y + (noise(place * 1.3) - 0.5) * 0.8);
	colour = mix(colour, mix(moss_dark, moss_light, smoothstep(0.3, 0.75, dabs)), lying * 0.92);
	ALBEDO = colour;
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
