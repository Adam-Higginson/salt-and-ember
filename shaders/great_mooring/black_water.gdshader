shader_type spatial;
render_mode specular_schlick_ggx;
// Still, deep water under the great chain. The lanterns draw gold streaks on
// it. Rings run out from the chain, over the only teal light in the room.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.012, 0.018, 0.05);
uniform vec3 glow : source_color = vec3(0.04, 0.62, 0.66);
uniform vec2 centre = vec2(0.0, -8.0);
// 0 asleep, 1 answering: how strongly the rings run.
uniform float stir : hint_range(0.0, 1.0) = 0.25;

varying vec2 at;

float height(vec2 p) {
	float t = TIME * 0.012;
	float still = texture(noise, p * vec2(0.035, 0.06) + vec2(t, -t * 0.7)).r;
	still += 0.5 * texture(noise, p * vec2(0.09, 0.16) - vec2(t * 1.3, t)).r;
	float r = length(p - centre);
	float ring = sin(r * 4.2 - TIME * 2.4) * exp(-r * 0.24) * smoothstep(1.0, 3.0, r);
	return still * 0.32 + ring * 0.075 * stir;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float e = 0.12;
	float h = height(at);
	vec3 n = normalize(vec3(h - height(at + vec2(e, 0.0)), e, h - height(at + vec2(0.0, e))));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float r = length(at - centre);
	float crest = smoothstep(0.004, 0.06, n.x * n.x + n.z * n.z);
	float pool = exp(-r * r * 0.035);
	ALBEDO = deep;
	EMISSION = glow * pool * (0.10 + 0.5 * crest) * (0.7 + 0.5 * stir);
	ROUGHNESS = 0.16;
	SPECULAR = 0.6;
}
