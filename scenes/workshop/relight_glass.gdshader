// Draws one ship of the two while the light spreads: see relight.gdshaderinc.
shader_type spatial;
render_mode blend_mix, cull_disabled;

#include "res://scenes/workshop/relight.gdshaderinc"

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float out_by = beyond(spot);
	if ((out_by > 0.0) == (warmed > 0.5)) {
		discard;
	}
	vec3 colour = texture(paint, UV).rgb * tone.rgb * COLOR.rgb;
	ALBEDO = colour;
	ROUGHNESS = rough;
	METALLIC = metal;
	float edge = exp(-abs(out_by) * mix(1.1, 1.8, warmed));
	EMISSION = ember.rgb * edge * mix(0.35, 1.5, warmed) * (0.35 + colour) + ember.rgb * lit_within;
	ALPHA = tone.a;
}
