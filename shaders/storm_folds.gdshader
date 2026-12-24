// The sea paints over the opaque volume. Draw the windblown folds once,
// from inside the storm shell, stopping at solid geometry or the waterline.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D bank_noise : filter_linear, repeat_enable;
uniform float amount;
uniform float flash;
uniform float after_strike = 2.;
uniform float sea_level;
uniform vec4 clearing;
// Whether its edge glows: burnt back by a light, and not when closing in.
uniform float burning = 1.0;
uniform vec4 keel;
uniform vec4 blades;
uniform float since_catch = 5.;
#include "res://shaders/lantern_mist.gdshaderinc"

void fragment() {
	float z = textureLod(depth, SCREEN_UV, 0.).r;
	vec4 hit = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2. - 1., z, 1.);
	float reach = length(hit.xyz) / max(hit.w, .0001);
	vec3 ray = normalize(mat3(INV_VIEW_MATRIX) * VERTEX);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 drift = vec3(.033, -.005, .018) * TIME;
	vec4 fog = vec4(0.);
	// Uneven spacing spends the detail on the nearest, fastest folds.
	for (int i = 0; i < 7; i++) {
		float r = float(i);
		float d = 3.5 + r * (1.5 + r * .65);
		if (d > reach + 2.) {
			break;
		}
		vec3 p = eye + d * ray;
		float height = p.y - sea_level;
		if (height < -1.8 && ray.y <= 0.) {
			break;
		}
		vec3 q = p * vec3(.033, .051, .033) + drift;
		float large = textureLod(bank_noise, q, 0.).r;
		q += (large - .5) * vec3(.47, -.35, .19);
		float curl = textureLod(bank_noise, q * 2.1 - drift * 2.8, 0.).r;
		// A third scale etches ragged edges into the high folds.
		vec3 wind = vec3(-.047, .003, .013) * TIME;
		float torn = textureLod(bank_noise, q * vec3(4.6, 6.8, 4.6) + wind + curl * .23, 0.).r;
		float spray = (torn - .5) * 1.5 + (curl - .5) * 1.8;
		float water = smoothstep(-1.8, 1.9, height + spray);
		float low = 1. - smoothstep(.3, 3.5, abs(height + spray));
		float sheet = .48 * large + .34 * curl + .18 * torn + low * (torn - .36) * .38;
		float cover = smoothstep(.39, .72, sheet);
		float edge = 4. * cover * (1. - cover);
		float pulse = sin(p.x * .37 + p.z * .25 - TIME * .92 + large * 6.);
		float glow = smoothstep(-.26, 1., pulse);
		vec3 light = mix(vec3(.022, .022, .052), vec3(.107, .068, .185), glow);
		light *= .34 + .65 * edge + .57 * torn;
		// A flash ripples across successive ridges then dies in the hollows.
		float bank = smoothstep(-.5, .55, sin(.135 * p.x + .1 * p.z + large * 2.));
		float lag = .04 * r + .13 * curl + .25 * bank;
		float echo = 1. - smoothstep(.025, .29, abs(after_strike - lag));
		light += vec3(.2, .14, .32) * echo * edge * (.25 + torn) * bank;
		light += vec3(.36, .21, .65) * flash * (.2 + edge) * (.35 + glow) * bank;
		float fade = smoothstep(-2., 2., reach - d) * water;
		fade *= smoothstep(2., 8., reach);
		light += vec3(.048, .046, .093) * low * smoothstep(.4, .68, torn);
		vec2 rim = lantern_mist(p, curl, TIME);
		fade *= mix(.04, 1., rim.x);
		light += rim.y * vec3(.24, .09, .018) * torn;
		if (keel.w > 0. && height < 3.5) {
			// Ragged spindrift skims the troughs. Leave a wake in it, which
			// fills back in after the oars come to rest.
			vec2 relative = p.xz - keel.xy;
			vec2 bow = vec2(cos(keel.z), sin(keel.z));
			float astern = -dot(relative, bow);
			float side = abs(dot(relative, vec2(-bow.y, bow.x)));
			float slope = .12 * clamp(astern, 0., 9.) * keel.w;
			float spray_height = height + .34 * sin(p.x * 1.2 + TIME * 1.6 + p.z);
			float scud = 1. - smoothstep(.15, 1.6, abs(spray_height + .45 * spray));
			float shelter = 1. - smoothstep(1.6, 4.8, length(relative));
			float cut = smoothstep(-3., -.4, astern) * (1. - smoothstep(2., 4.8 + 8. * keel.w, astern));
			float trench = 1. - smoothstep(1., 2.4 + slope, side + .5 * spray);
			float blade = min(distance(blades.xy, p.xz), distance(blades.zw, p.xz));
			float eddy = 1. - smoothstep(.1, .88, abs(blade - since_catch * 1.47));
			eddy *= 1. - smoothstep(.14, 1.2, since_catch);
			cover = max(cover, scud * smoothstep(.31, .66, torn) * .9);
			fade *= 1. - .93 * max(cut * trench, shelter);
			light += scud * (vec3(.18, .14, .28) * torn + vec3(.58, .26, .11) * eddy);
		}
		if (clearing.w > 0.) {
			float radius = distance(p, clearing.xyz) - clearing.w;
			float front = radius + (curl - .5) * 4. + (torn - .5) * 2.;
			fade *= smoothstep(-3., 3., front);
			if (keel.w <= 0.) {
				float flare = burning * (1. - smoothstep(.0, 8., abs(front - 2.)));
				light += vec3(1.6, .58, .11) * flare * (.31 + torn);
				cover = max(cover, flare * edge);
			}
		}
		float weight = (.051 + r * .092) * fade * cover * (1. - fog.a);
		fog += vec4(light, 1.) * weight;
	}
	ALBEDO = fog.rgb / max(.001, fog.a);
	ALPHA = fog.a * amount;
}
