shader_type spatial;
// An edge of light round the briarthorn, cold by night and gold by day, warming as it gets angry,
// so it stands off what is behind it.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec3 colour : source_color = vec3(0.49, 1.0, 0.78);
uniform float strength = 0.35;
// By day it is the sun's: weaker close to, where you can see it well enough, and none underneath.
uniform float sunlit : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float sun = mix(0.4, 1.0, smoothstep(5.5, 9.0, -VERTEX.z)) * mix(0.25, 1.0, smoothstep(-0.5, 0.3, up));
	ALBEDO = colour * edge * strength * mix(1.0, sun, sunlit);
}
