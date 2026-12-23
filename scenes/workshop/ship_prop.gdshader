// Our ready-made props aboard the Salt and Ember: their own painted picture,
// aged with salt and dust until the great lantern's light reaches them.
shader_type spatial;
#include "res://scenes/workshop/relight.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 dust : source_color = vec3(0.42, 0.46, 0.46);
// How brightly the flame painted on it shines once she's lit: for lanterns.
uniform float flame_within = 0.0;

varying float up;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	float lit = reach > 0.0 ? 1.0 : 0.0;
	float edge = 0.0;
	if (reach > 0.0 && reach < WHOLE) {
		float out_by = beyond(spot);
		lit = 1.0 - smoothstep(-0.5, 0.1, out_by);
		edge = exp(-abs(out_by) * mix(2.6, 1.5, lit)) * mix(0.3, 3.2, lit);
	}
	vec3 fresh = texture(albedo_texture, UV).rgb * tint.rgb;
	float bright = dot(fresh, vec3(0.3, 0.59, 0.11));
	vec3 old = mix(vec3(bright), fresh, 0.3) * vec3(0.66, 0.74, 0.76);
	float settled = smoothstep(0.2, 0.9, up) * (0.45 + 0.4 * cloud(spot * 6.0));
	old = mix(old, dust * (0.55 + bright), settled * 0.65);
	ALBEDO = mix(old, fresh, lit);
	ROUGHNESS = mix(0.95, 0.72, lit);
	SPECULAR = 0.35;
	float flame = smoothstep(0.35, 0.7, fresh.r) * smoothstep(0.25, 0.6, fresh.r - fresh.b);
	EMISSION = mix(ember.rgb, vec3(1.0, 0.78, 0.42), fresh.g) * flame * flame_within * lit + ember.rgb * edge * (0.35 + ALBEDO);
}
