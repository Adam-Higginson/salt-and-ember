shader_type spatial;
// Woven, hand-sewn cloth seen close to (#1146): linen with raised thread on it, a
// down of loose fibre at its edge, and light through it where it is thin.
render_mode cull_disabled, depth_draw_opaque;
#include "res://shaders/soft_paint.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Red, green: weave, folds and stitches. Blue: hollows. Alpha: how thin and worn.
uniform sampler2D form_map : filter_linear_mipmap_anisotropic, repeat_disable, hint_normal;
uniform float form_strength = 1.0;
uniform vec3 fuzz_colour : source_color = vec3(0.70, 0.76, 0.88);
uniform float fuzz : hint_range(0.0, 1.0) = 0.30;
uniform float through : hint_range(0.0, 1.0) = 0.55;

varying float wet;
varying float thin;

void vertex() {
	wet = clamp(surface.y, 0.0, 1.0);
}

void fragment() {
	vec4 form = texture(form_map, UV);
	NORMAL_MAP = vec3(form.rg, 1.0);
	NORMAL_MAP_DEPTH = form_strength * mix(1.0, 0.65, wet);
	thin = form.a;
	ALBEDO = soaked(texture(albedo_texture, UV).rgb, wet, 0.46) * mix(0.70, 1.0, form.b);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_strength * mix(0.75, 1.0, form.b);
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float lit = lit_by(facing, ATTENUATION, LIGHT_IS_DIRECTIONAL);
	vec3 light = capped(LIGHT_COLOR) * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	DIFFUSE_LIGHT += light * paint_response(facing, lit);
	float open = LIGHT_IS_DIRECTIONAL ? smoothstep(0.1, 0.9, ATTENUATION) : 1.0;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	SPECULAR_LIGHT += light * fuzz_colour * edge * fuzz * smoothstep(-0.4, 0.5, facing) * (1.0 - 0.8 * wet) * open;
	// Light from the far side, warmed by the cloth.
	DIFFUSE_LIGHT += light * through * thin * smoothstep(0.0, 0.9, -facing) * vec3(1.05, 0.95, 0.82) * open;
	float gleam = max(0.0, dot(NORMAL, normalize(LIGHT + VIEW)));
	SPECULAR_LIGHT += light * lit * (0.015 * pow(gleam, 8.0) + 0.16 * wet * pow(gleam, 26.0));
}
