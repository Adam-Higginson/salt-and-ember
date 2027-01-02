shader_type spatial;
// Pale as a pearl, with a slit that follows you (#1180). UV is the eye seen from the front.
uniform vec2 gaze = vec2(0.0);
uniform float shine : hint_range(0.0, 4.0) = 1.0;
// 0 a hair, 1 wide.
uniform float pupil : hint_range(0.0, 1.0) = 0.07;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 at = (UV - 0.5) * 2.0 - gaze;
	float r = length(at);
	float a = atan(at.y, at.x);
	float rays = texture(grain, vec2(a * 0.9, r * 0.16)).r;
	vec3 pearl = mix(vec3(0.72, 0.8, 0.8), vec3(0.93, 0.84, 0.87), rays);
	pearl = mix(pearl, vec3(0.55, 0.78, 0.82), smoothstep(0.3, 0.75, texture(grain, at * 0.35 + 0.2).r) * 0.5);
	pearl *= mix(1.0, 0.3, smoothstep(0.55, 1.05, r));
	float slit = abs(at.x) / max(0.02, mix(0.07, 0.3, pupil) * sqrt(max(0.0, 1.0 - pow(abs(at.y) / 0.66, 2.0))));
	float dark = 1.0 - smoothstep(0.75, 1.1, slit);
	vec3 rim = vec3(0.04, 0.34, 0.44) * smoothstep(2.6, 1.0, slit);
	ALBEDO = mix(pearl, rim, smoothstep(2.6, 1.0, slit) * 0.7) * (1.0 - dark);
	EMISSION = (pearl * 0.3 * (1.0 - smoothstep(2.4, 1.0, slit)) + rim * 0.5) * (1.0 - dark) * shine;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
