// The face below the water. The same mask, the size of a village green. It has
// no light of its own: only as much as reaches down to it.
shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform vec3 pale : source_color = vec3(0.45, 0.47, 0.5);
uniform float shown : hint_range(0.0, 1.0) = 1.0;
varying vec3 here;

void vertex() {
	here = VERTEX;
}

void fragment() {
	float worn = texture(field, here.xy * 1.1).r * 0.6 + texture(field, here.xy * 4.7).r * 0.4;
	float turned = pow(max(dot(NORMAL, VIEW), 0.0), 1.7);
	// Silt passes over it, so it is never all there at once.
	float silt = texture(field, here.xy * 0.5 + vec2(TIME * 0.006, TIME * 0.004)).r;
	turned *= smoothstep(0.62, 0.36, silt - shown * 0.16);
	vec3 colour = pale * mix(0.35, 1.0, smoothstep(0.3, 0.62, worn)) * (0.03 + 0.97 * turned);
	ALBEDO = colour * shown;
}
