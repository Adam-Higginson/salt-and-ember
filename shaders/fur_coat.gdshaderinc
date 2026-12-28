// A coat of fur, painted and then grown (#1146). The body is drawn once as the
// undercoat, then again as a few thin see-through shells, each a little further out
// and combed further back, showing only the brushed locks that stand that tall. The
// locks come from a picture (coat_map), not from noise, so they are strokes rather
// than grain, and blur away with distance instead of glittering.
#include "res://shaders/soft_paint.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Red, green: which way it is combed, along the skin. Blue: how long. Alpha: how tall each lock stands.
uniform sampler2D coat_map : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
// Red, green: small shapes. Blue: shading. Alpha: bare, moist leather.
uniform sampler2D form_map : filter_linear_mipmap_anisotropic, repeat_disable, hint_normal;
uniform float height : hint_range(0.0, 1.0) = 0.0;
uniform float fur_length = 0.0095;
// How far the tips are combed over, against how far they stand up.
uniform float combed = 1.5;
uniform float standing = 0.62;
uniform float form_strength = 1.0;
uniform float sheen : hint_range(0.0, 1.0) = 0.22;
uniform float edge_glow : hint_range(0.0, 2.0) = 0.32;
// Whether something is worn over the part of the coat the second UV marks.
uniform float covered : hint_range(0.0, 1.0) = 0.0;

// How far along the arm (metres, arms out) the sleeve worn over this coat ends; 0 for no sleeve.
instance uniform float sleeve_end : instance_index(3) = 0.0;

varying float grown;
varying vec3 lie;
varying float wet;
varying float pressed;
varying float hem_shade;
varying vec2 finish;

void vertex() {
	vec4 coat = textureLod(coat_map, UV, 1.0);
	wet = clamp(surface.y, 0.0, 1.0);
	float in_under = (UV2.x - 0.5) * 80.0;
	pressed = covered * smoothstep(-6.0, 1.5, in_under);
	hem_shade = covered * smoothstep(-13.0, -1.0, in_under);
	if (sleeve_end > 0.0 && UV2.y > 0.3) {
		// The same at a wrist: flat inside the sleeve, and in its shade for a little way out.
		float out_of = UV2.y - sleeve_end;
		pressed = 1.0 - smoothstep(-0.020, -0.004, out_of);
		hem_shade = 1.0 - smoothstep(-0.006, 0.026, out_of);
	}
	grown = coat.b * (1.0 - pressed);
	vec3 across = normalize(TANGENT);
	vec3 up = normalize(BINORMAL);
	vec3 way = across * (coat.r * 2.0 - 1.0) + up * (coat.g * 2.0 - 1.0);
	way = normalize(way + vec3(1e-5));
	float h = height;
	VERTEX += (NORMAL * h * standing * (1.0 - 0.40 * wet)
			+ way * combed * h * h * (1.0 + 0.35 * wet)
			+ vec3(0.0, -0.22 - 0.35 * wet, 0.0) * h * h) * grown * fur_length;
	lie = normalize((MODELVIEW_MATRIX * vec4(way, 0.0)).xyz);
}

void fragment() {
	vec2 step_x = dFdx(UV);
	vec2 step_y = dFdy(UV);
	vec4 coat = textureGrad(coat_map, UV, step_x, step_y);
	float lock = coat.a;
#ifdef SHELL
	// Most of a layer is the gaps between its locks: leave those before paying for them.
	float bar = mix(0.20, 0.86, height);
	float soft = mix(0.20, 0.13, height) * mix(1.0, 0.6, wet);
	if (grown < 0.03 || lock < bar - soft) {
		discard;
	}
#endif
	vec4 form = textureGrad(form_map, UV, step_x, step_y);
	vec3 paint = textureGrad(albedo_texture, UV, step_x, step_y).rgb;
	float bare = form.a;
	float shade = form.b;
	NORMAL_MAP = vec3(form.rg, 1.0);
	NORMAL_MAP_DEPTH = form_strength * mix(1.0, 0.45, height);
#ifdef SHELL
	ALPHA = smoothstep(bar - soft, bar + soft, lock) * mix(0.85, 0.55, height)
			* smoothstep(0.03, 0.16, grown);
	paint *= mix(0.86, 1.10, height) * mix(0.93, 1.05, lock);
	shade = mix(shade, 1.0, height * 0.6);
#else
	// The undercoat, seen down between the locks.
	paint *= mix(1.0, mix(0.70, 1.0, smoothstep(0.15, 0.75, lock)), smoothstep(0.05, 0.4, grown));
	SPECULAR = 0.0;
#endif
	// Whatever is worn sits close, and shades the fur beside it.
	paint *= mix(vec3(1.0), vec3(0.52, 0.48, 0.55), hem_shade);
	ALBEDO = soaked(paint, wet * (1.0 - bare), 0.40) * mix(0.72, 1.0, shade);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_strength * mix(0.80, 1.0, shade);
	AO_LIGHT_AFFECT = 0.0;
	finish = vec2(bare, smoothstep(0.02, 0.3, coat.b) * (1.0 - bare));
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float lit = lit_by(facing, ATTENUATION, LIGHT_IS_DIRECTIONAL);
	vec3 light = capped(LIGHT_COLOR) * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	DIFFUSE_LIGHT += light * paint_response(facing, lit);
	vec3 half_way = normalize(LIGHT + VIEW);
	// Fur shines across the way it lies, in a broad soft band.
	float along = dot(normalize(lie), half_way);
	float band = pow(sqrt(max(0.0, 1.0 - along * along)), mix(18.0, 34.0, wet)) * smoothstep(0.0, 0.7, facing);
	SPECULAR_LIGHT += light * band * mix(sheen, 0.28, wet) * finish.y * (ALBEDO * 2.0 + 0.02 + 0.03 * wet) * lit;
	// A light behind her catches the tips.
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	float behind = smoothstep(-0.5, 0.35, facing) * (0.35 + 0.65 * smoothstep(0.35, -0.8, dot(LIGHT, VIEW)));
	SPECULAR_LIGHT += light * edge * behind * edge_glow * finish.y * (ALBEDO * 1.8 + 0.04)
			* (LIGHT_IS_DIRECTIONAL ? smoothstep(0.1, 0.9, ATTENUATION) : 1.0);
	// The nose: moist, so a soft gleam with a small bright heart.
	float gleam = max(0.0, dot(NORMAL, half_way));
	SPECULAR_LIGHT += light * finish.x * lit * (0.03 * pow(gleam, 9.0) + 0.05 * pow(gleam, 36.0));
}
