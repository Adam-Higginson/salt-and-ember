// The face below the water. The same mask, the size of a village, and hurt wherever the mask is.
// It has no light of its own: only as much as reaches down to it.
shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform vec3 pale : source_color = vec3(0.54, 0.59, 0.63);
// The water's own dark, which it is lost in when it isn't shown.
uniform vec3 deep : source_color = vec3(0.012, 0.013, 0.024);
uniform float shown : hint_range(0.0, 1.0) = 1.0;
uniform float crack : hint_range(0.0, 1.0) = 0.0;
// How far it has broken up, from 0 to 1.
uniform float erosion : hint_range(0.0, 1.0) = 0.0;
varying vec3 here;

#include "res://hollow/breaks.gdshaderinc"

void vertex() {
	here = VERTEX;
}

void fragment() {
	vec2 p = here.xy;
	float grain = texture(field, p * 4.7).r;
	float worn = texture(field, p * 1.1).r * 0.6 + grain * 0.4;
	float turned = pow(max(dot(NORMAL, VIEW), 0.0), 1.0);
	// Silt passes over it, so it is never all there at once.
	float silt = texture(field, p * 0.5 + vec2(TIME * 0.006, TIME * 0.004)).r;
	turned *= mix(0.25, 1.0, smoothstep(0.64, 0.4, silt - shown * 0.12));
	vec3 colour = pale * mix(0.35, 1.0, smoothstep(0.3, 0.62, worn)) * (0.03 + 0.97 * turned);
	// Brow and cheek fall away into the dark, so it is a head and not a plate.
	colour *= 0.35 + 0.65 * smoothstep(0.34, 0.02, length(p * vec2(1.25, 0.8)));
	vec3 broken = breaks(p, crack, field, grain, 2.8);
	float gone = max(broken.x, broken.z);
	colour = mix(colour, vec3(0.0), gone);
	colour += vec3(0.05, 0.11, 0.1) * broken.y * (1.0 - broken.z) * smoothstep(0.3, 0.95, crack);
	if (erosion > 0.0) {
		// It goes from the breaks outwards, in plates.
		float plates = texture(field, p * 0.9 + 0.2).r * 0.7 + texture(field, p * 3.1).r * 0.3;
		float left = 0.2 + plates * 0.75 - gone * 0.25 - erosion * 1.05;
		if (left < 0.0) {
			discard;
		}
		float edge = 1.0 - smoothstep(0.0, 0.05, left);
		colour = mix(colour, vec3(0.3, 0.42, 0.5), edge * 0.7);
	}
	ALBEDO = mix(deep, colour, shown);
}
