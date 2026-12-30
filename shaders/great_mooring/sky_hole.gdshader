shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// A ragged hole in the cavern roof with the evening behind it.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 core : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 rim : source_color = vec3(0.93, 0.60, 0.47);
// Daylight on the broken lip.
uniform vec3 lip : source_color = vec3(0.52, 0.27, 0.16);
uniform float energy = 1.35;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Broken rock: a few big bites, then small chips.
	float angle = atan(p.y, p.x);
	float bite = 0.10 * sin(angle * 3.0 + 0.7) + 0.07 * sin(angle * 5.0 + 2.1)
			+ 0.035 * sin(angle * 11.0) + 0.02 * sin(angle * 23.0 + 1.3);
	float edge = length(p) + bite;
	float cloud = texture(noise, UV * vec2(0.45, 0.8) + TIME * 0.0015).r;
	vec3 sky = mix(rim, core, smoothstep(0.3, 0.62, cloud + 0.25 * (0.5 - UV.y)));
	// The rock round it is lit by it, so the edge glows out instead of stopping.
	float open_air = smoothstep(0.66, 0.5, edge);
	ALBEDO = mix(lip, sky * energy, open_air);
	ALPHA = smoothstep(0.92, 0.56, edge);
}
