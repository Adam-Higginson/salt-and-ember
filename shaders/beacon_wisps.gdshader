shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/fog_banks.gdshaderinc"

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool steam = false;
uniform float seed = 0.;
uniform float strength = 1.;

void fragment() {
	vec2 uv = UV;
	float t = TIME + seed;
	if (steam) {
		float rise = 1. - uv.y;
		vec2 flow = vec2(uv.x * 6. - t * .29, uv.y * 4. + t * .85);
		float roll = billows(flow);
		float fray = billows(flow * 2.3 + roll * 2. + seed);
		float x = uv.x - .42 - rise * (.15 + .21 * (roll - .5));
		float body = 1. - smoothstep(.225, .345 + rise * .08, abs(x));
		body *= smoothstep(0., .09, rise) * (1. - smoothstep(.12, 1., rise));
		body *= smoothstep(0., .09, min(uv.x, 1. - uv.x));
		ALBEDO = mix(vec3(.09, .12, .19), vec3(.4, .47, .59), roll);
		ALPHA = strength * body * smoothstep(.15, .94, roll * .72 + fray * .38);
	} else {
		vec2 q = uv * vec2(5., 1.8) + vec2(t * .11, seed);
		float roll = billows(q + billows(q * .7 - t * .09) * 2.3);
		float fray = billows(q * 2.5 + vec2(-t * .25, t * .03));
		float crest = uv.y + roll * 1.1 + fray * .32;
		float margin = smoothstep(.0, .21, min(uv.x, 1. - uv.x));
		margin *= smoothstep(.0, .18, uv.y) * (1. - smoothstep(.69, 1., uv.y));
		ALBEDO = mix(vec3(.024, .034, .086), vec3(.24, .23, .37), fray * roll * 1.6);
		// Feather against the actual wave surface and the legs of the tower.
		float depth = textureLod(scene_depth, SCREEN_UV, 0.).r;
		vec4 hit = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2. - 1., depth, 1.);
		float gap = VERTEX.z - hit.z / hit.w;
		float height = (INV_VIEW_MATRIX * vec4(VERTEX, 1.)).y;
		margin *= smoothstep(0., 9., gap) * smoothstep(-.45, 1.65, height);
		ALPHA = strength * smoothstep(1.06, 1.64, crest) * margin;
	}
}
