shader_type spatial;
// Old brass or gold, worn bright where it is handled (#1146): a painted metal that
// shows a warm sky above and a dark ground below rather than a mirror's picture.
#include "res://shaders/soft_paint.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 paint = texture(albedo_texture, UV).rgb;
	vec3 back = reflect(-normalize(VIEW), normalize(NORMAL));
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float sky = dot(back, up);
	paint *= mix(0.42, 1.12, smoothstep(-0.35, 0.55, sky));
	paint = mix(paint, vec3(1.0, 0.86, 0.55), 0.40 * smoothstep(0.55, 0.85, sky) * dot(paint, vec3(0.5)));
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_strength;
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float lit = lit_by(facing, ATTENUATION, LIGHT_IS_DIRECTIONAL);
	vec3 light = capped(LIGHT_COLOR) * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	DIFFUSE_LIGHT += light * paint_response(facing, lit);
	float gleam = max(0.0, dot(NORMAL, normalize(LIGHT + VIEW)));
	SPECULAR_LIGHT += light * lit * ALBEDO * (1.1 * pow(gleam, 12.0) + 2.6 * pow(gleam, 80.0));
}
