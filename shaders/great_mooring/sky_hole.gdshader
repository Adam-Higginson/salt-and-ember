shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// A ragged hole in the cavern roof with the evening behind it.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 core : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 rim : source_color = vec3(0.93, 0.60, 0.47);
// Daylight on the broken lip.
uniform vec3 lip : source_color = vec3(0.13, 0.08, 0.075);
uniform float energy = 0.5;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Broken rock: a few big bites, then small chips.
	float angle = atan(p.y, p.x);
	float bite = 0.1 * sin(angle * 2.0 + 0.7) + 0.55 * (texture(noise, p * 0.21).r - 0.5)
			+ 0.3 * (texture(noise, p * 0.7 + 0.4).r - 0.5);
	float edge = length(p) + bite;
	float cloud = texture(noise, UV * vec2(0.45, 0.8) + TIME * 0.0015).r;
	vec3 sky = mix(rim, core, smoothstep(0.3, 0.62, cloud + 0.25 * (0.5 - UV.y)));
	// Deeper overhead and brightest low down, like any evening.
	sky *= mix(vec3(0.62, 0.72, 0.95), vec3(1.1, 1.0, 0.88), smoothstep(-0.6, 0.6, p.y + (cloud - 0.5) * 0.7));
	// The rock round it is lit by it, so the edge glows out instead of stopping.
	float open_air = smoothstep(0.62, 0.36, edge);
	ALBEDO = mix(lip, sky * energy, open_air);
	ALPHA = smoothstep(0.96, 0.42, edge);
}
