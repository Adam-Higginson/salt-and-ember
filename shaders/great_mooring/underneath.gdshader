shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Something long and dark going by just under black water (#1180): the dark of it, with a ragged
// edge, and the water it pushes up in front, which is all that shows it is there.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 dark : source_color = vec3(0.0, 0.012, 0.02);
uniform vec3 pushed : source_color = vec3(0.16, 0.42, 0.44);
// How much of it can be seen.
uniform float shows = 0.0;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float ragged = (texture(noise, UV * vec2(0.5, 1.4) + TIME * 0.03).r - 0.5) * 0.45;
	// Blunt in front and drawn out behind.
	float wide = mix(0.25, 0.8, smoothstep(-1.0, 0.45, at.y));
	float out_here = length(vec2(at.x / wide, at.y)) + ragged;
	float body = smoothstep(0.85, 0.5, out_here);
	float bow = smoothstep(0.7, 0.86, out_here) * smoothstep(1.05, 0.9, out_here) * smoothstep(-0.3, 0.9, at.y);
	ALBEDO = mix(dark, pushed, bow);
	ALPHA = max(body * 0.9, bow * 0.38) * shows;
}
