// The face below the water. The same mask, the size of a village, and hurt wherever the mask is.
// It has no light of its own, only as much as reaches down to it, but for its breaks: they
// burn, whether the rest of it is shown or not, and flare when it's struck.
shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform vec3 pale : source_color = vec3(0.48, 0.53, 0.57);
// The water's own dark, which it is lost in when it isn't shown.
uniform vec3 deep : source_color = vec3(0.012, 0.013, 0.024);
uniform float shown : hint_range(0.0, 1.0) = 1.0;
uniform float crack : hint_range(0.0, 1.0) = 0.0;
// The last cut, from 1 as it lands to 0.
uniform float struck : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ember : source_color = vec3(1.0, 0.42, 0.09);
// How brightly the breaks burn at rest, and how much more when struck.
uniform float burn = 1.3;
uniform float flare = 3.5;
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
	vec3 broken = breaks(p, crack, field, grain, 2.0);
	float gone = max(broken.x, broken.z);
	colour = mix(colour, vec3(0.0), gone);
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
	// Whitest in the middle of a break, with its light on the bone to either side.
	float spill = breaks(p, crack, field, 0.5, 14.0).y;
	float heat = (burn + flare * struck) * smoothstep(0.0, 0.06, crack) * (1.0 - erosion);
	heat *= 0.85 + 0.15 * sin(TIME * 2.3 + grain * 9.0);
	vec3 fire = ember * (broken.x * 0.45 + spill * spill * 0.3);
	fire += mix(ember, vec3(1.0, 0.86, 0.6), 0.7) * broken.y * 1.1;
	ALBEDO = mix(deep, colour, shown) + fire * heat * (1.0 - broken.z);
}
