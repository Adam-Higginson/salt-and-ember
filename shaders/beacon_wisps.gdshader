shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/fog_banks.gdshaderinc"

uniform bool steam = false;
uniform float seed = 0.;
uniform float strength = 1.;

void fragment() {
	vec2 uv = UV;
	float t = TIME + seed;
	if (steam) {
		// A narrow thread torn away from the wet lip of the brazier.
		float rise = 1. - uv.y;
		float curl = sin(rise * 11. - t * 2.) * .047 + sin(rise * 5. - t) * .06;
		float x = uv.x - .36 - rise * (.26 + curl);
		float body = 1. - smoothstep(.0, .028 + rise * .18, abs(x));
		float bits = billows(vec2(uv.x * 6., uv.y * 5. + t * 1.4));
		ALBEDO = vec3(.31, .38, .53);
		ALPHA = strength * body * bits * smoothstep(0., .06, rise) * (1. - rise);
	} else {
		vec2 q = uv * vec2(5., 1.8) + vec2(t * .11, seed);
		float roll = billows(q + billows(q * .7 - t * .09) * 2.3);
		float fray = billows(q * 2.5 + vec2(-t * .25, t * .03));
		float crest = uv.y + roll * 1.1 + fray * .32;
		float margin = smoothstep(.0, .21, min(uv.x, 1. - uv.x));
		margin *= smoothstep(.0, .18, uv.y) * (1. - smoothstep(.69, 1., uv.y));
		ALBEDO = mix(vec3(.024, .034, .086), vec3(.24, .23, .37), fray * roll * 1.6);
		ALPHA = strength * smoothstep(1.06, 1.64, crest) * margin;
	}
}
