shader_type spatial;
// Whiskers (#1146). Never thinner than a pixel: further off they fade instead, so
// they don't break into dashes. They lag a little behind the head that carries them.
render_mode cull_disabled, blend_mix, depth_draw_opaque;
#include "res://shaders/soft_paint.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.95, 0.92, 0.86);
// How far the tips are swept, in metres in the model's own space.
instance uniform vec3 sway : instance_index(2) = vec3(0.0);

varying float shown;

void vertex() {
	float t = UV.x;
	float own = fract(UV.y * 7.31);
	vec3 idle = vec3(0.0, sin(TIME * (0.7 + own * 0.5) + own * 20.0), cos(TIME * (0.5 + own * 0.4) + own * 11.0)) * 0.0007;
	VERTEX += (sway * (0.7 + 0.6 * own) + idle + vec3(0.0, -0.006, 0.0) * clamp(surface.y, 0.0, 1.0)) * t * t;
	float across = 0.00067 * pow(max(1.0 - t, 0.0), 0.75) + 0.00008;
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float pixel = max(-at.z, 0.01) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5);
	float want = max(across, pixel * 0.60);
	shown = clamp(across / want, 0.0, 1.0);
	VERTEX += NORMAL * (want - across);
}

void fragment() {
	ALBEDO = colour * mix(0.78, 1.0, UV.x);
	// Further off they thin away faster than they shrink, or a dozen of them add up to a moustache.
	ALPHA = pow(clamp(shown * 1.15, 0.0, 1.0), 1.8) * smoothstep(0.0, 0.04, UV.x);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_strength;
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	// A hair is lit from all round, and glows when the light is behind it.
	vec3 light = capped(LIGHT_COLOR) * ATTENUATION;
	DIFFUSE_LIGHT += light * mix(0.65, 1.25, smoothstep(0.3, -0.8, dot(LIGHT, VIEW)));
}
