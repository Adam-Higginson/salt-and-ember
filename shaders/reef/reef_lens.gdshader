// The picture as it is under water, for a camera that may be above the surface, below it, or half
// in it (#1143). A sheet over the whole screen, drawn after everything solid: each pixel asks
// whether its own bit of the lens is under the waves, and only if it is does the water touch it.
// What's seen through the surface (the sky, the jetty) is reef_under.gdshader's, drawn after this.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/reef/reef_optics.gdshaderinc"
#include "res://shaders/reef/reef_waves.gdshaderinc"

uniform sampler2D picture : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D distances : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D facings : hint_normal_roughness_texture, filter_nearest, repeat_disable;
// How many looks a shaft of light is built from: the quality setting.
uniform float shaft_steps : hint_range(0.0, 32.0) = 12.0;
uniform float shaft_reach = 26.0;
// How far a wide-open eye brightens the dim, 1 not at all.
uniform float eye_opens = 1.0;
uniform vec3 lamp_spot = vec3(0.0, -1000.0, 0.0);
uniform vec3 lamp_colour : source_color = vec3(1.0, 0.72, 0.36);
uniform float lamp_power = 0.0;
// Where the swimmer's middle is: they are the one to look at, and never just a dark shape.
uniform vec3 swimmer_at = vec3(0.0, 1000.0, 0.0);
// How close to the end of a breath: 0 none, 1 spent.
uniform float need = 0.0;
// How far the eye is under the water, in metres: less than 0 above it.
uniform float eye_below = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float speckle(vec2 at) {
	return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
}

uniform float cavern = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec4 view = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, 1.0, 1.0);
	vec3 view_ray = normalize(view.xyz / view.w);
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(view_ray, 0.0)).xyz);
	float line = lens_under(eye, ray, -view_ray.z);
	float soft = max(fwidth(line) * 1.5, 0.0005);
	float wet = smoothstep(-soft, soft, line);
	// Water climbs the glass a little: a bright lip along the line, and a dark one under it.
	float lip = 1.0 - smoothstep(0.0, 0.008, abs(line - 0.002));
	// The sea is drawn from points a stride apart, so by the eye it can stand a few centimetres off
	// where the waves say. From just over it, looking down, there is water whether it is drawn or not.
	if (eye_below > -0.14) {
		wet = max(wet, smoothstep(0.0, -0.01, ray.y) * smoothstep(-0.14, -0.10, eye_below));
	}
	if (wet <= 0.0 && lip <= 0.0) {
		discard;
	}
	vec2 bent = uv + vec2(0.0, lip * 0.03);
	// A slow sway in what you see, as the water moves in front of your eyes.
	float t = TIME;
	bent += wet * (1.0 - lip) * 0.0011 * vec2(sin(uv.y * 31.0 + t * 1.3) + sin(uv.y * 17.0 - t * 0.9),
			cos(uv.x * 27.0 + t * 1.1));
	float depth_at = texture(distances, bent).r;
	vec4 hit = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, max(depth_at, 0.000001), 1.0);
	float far = length(hit.xyz / hit.w);
	bool open = depth_at <= 0.0;
	float still = surface_at(eye.xz + ray.xz * min(far, 6.0));
	float below = still - eye.y;
	bool out_of_it = false;
	bool by_the_cut = cut_shows > 0.0;
	if (ray.y > 0.0005) {
		float up = max(below, 0.0) / ray.y;
		if (up < far || open) {
			far = up;
			out_of_it = true;
		}
	} else if (open) {
		far = 400.0;
	}
	far = min(far, 400.0);
	// Depths are from the water's own level here.
	vec3 from = vec3(eye.x, -max(below, 0.0), eye.z);
	vec3 spot = from + ray * far;
	vec3 colour = texture(picture, bent).rgb;
	if (out_of_it) {
		// From under it, what's above is only seen through the round window overhead: nearer the
		// level, the surface is a mirror (reef_under.gdshader's). Without this, the far clouds
		// stand in the water for the moment the eye is just under.
		colour *= mix(1.0, smoothstep(0.56, 0.70, ray.y), smoothstep(-0.02, 0.01, eye_below));
	}
	if (!out_of_it) {
		// Which way the seen thing faces, for the light that falls on it.
		vec3 there = eye + ray * far;
		vec3 facing = texture(facings, bent).xyz * 2.0 - 1.0;
		facing = normalize((INV_VIEW_MATRIX * vec4(facing, 0.0)).xyz + vec3(0.0, 0.0001, 0.0));
		vec3 lit = light_under(spot, facing, far, t);
		float dark = by_the_cut ? shut_in(spot) : 0.0;
		// Never quite nothing: there is always a shape to steer by.
		lit *= 1.0 - 0.94 * dark;
		float hero = 1.0 - smoothstep(0.75, 1.35, distance(there, swimmer_at));
		if (hero > 0.0) {
			lit = mix(lit, max(lit * 1.15, vec3(1.02, 0.98, 0.90) * mix(0.55, 1.0, min(daylight, 1.0)) * (1.0 - 0.72 * dark)), hero);
			float rim = pow(1.0 - max(dot(facing, -ray), 0.0), 2.5);
			colour += water_glow * rim * hero * (0.05 + 0.16 * daylight) * (1.0 - 0.5 * dark);
		}
		// Lamps carry their own light: only the water between takes from it.
		float lamp_far = distance(there, lamp_spot);
		vec3 lamp = lamp_colour * lamp_power / (1.0 + lamp_far * lamp_far * 0.55)
				* (0.35 + 0.65 * max(dot(facing, normalize(lamp_spot - there)), 0.0))
				* soaked(lamp_far);
		// Bright things of their own (a lantern, a jelly) glow through without the day.
		float own = smoothstep(1.2, 2.6, max(colour.r, max(colour.g, colour.b)));
		colour *= mix(lit + lamp * 3.0, vec3(1.0), own);
		colour *= exp(-(soak + murk) * far);
	} else {
		colour = vec3(0.0);
	}
	vec3 mist = by_the_cut ? haze_past_the_cut(from, ray, far) : haze(from, ray, far);
	// Bright sand a long way off would be a pale slab hanging in the water. It goes into the haze
	// sooner than dark shapes do, so that rocks and the chain keep their outlines.
	colour -= max(colour - mist * 0.18, vec3(0.0)) * smoothstep(12.0, 34.0, far);
	vec3 seen = colour + mist;
	if (out_of_it && eye_below < 0.25) {
		// Closer than a camera can see, the surface isn't drawn: fill in the mirror it would be.
		float reaches = (eye_below - 0.03) / max(ray.y, 0.001) * -view_ray.z;
		seen = max(seen, haze(vec3(eye.x, -0.05, eye.z), vec3(ray.x, -ray.y, ray.z), 60.0)
				* (1.0 - smoothstep(0.05, 0.07, reaches)));
	}
	// Shafts: the same net of light, seen edge on in the water itself.
	if (shaft_strength > 0.0 && shaft_steps > 0.0) {
		float reach = min(far, shaft_reach);
		float step_far = reach / shaft_steps;
		float jitter = speckle(FRAGCOORD.xy);
		float toward = max(dot(ray, sun_under), 0.0);
		vec3 beams = vec3(0.0);
		for (float i = 0.0; i < shaft_steps; i += 1.0) {
			float along = (i + jitter) * step_far;
			vec3 at = from + ray * along;
			if (at.y > 0.0) {
				break;
			}
			float beam = caustics_at(at, t * 0.8, 2.6);
			beam = smoothstep(0.35, 1.9, beam);
			if (beam > 0.01) {
				beam *= sun_reaches(at, 2.0);
				if (by_the_cut) {
					beam *= 1.0 - shut_in(at);
				}
				beams += beam * sun_at(-at.y) * soaked(-at.y * 1.05 + along) * (1.0 - exp(at.y * 1.4))
						* exp(-murk * along);
			}
		}
		seen += beams * step_far * daylight * shaft_strength
				* (0.030 + 0.20 * pow(toward, 5.0)) * (1.0 - 0.7 * smoothstep(9.0, 24.0, -from.y));
	}
	// Inside the vault, rock occludes the surface glow over the drop.
	if (cavern > 0.0) {
		float deep = smoothstep(7., 14., -from.y - ray.y * min(far, 12.));
		vec3 dark = colour * vec3(1.06, 0.92, 0.97) + mist * vec3(.22, .53, .88);
		dark *= 1. - .44 * deep;
		dark += vec3(.002, .024, .052) * deep * smoothstep(6., 14., far);
		seen = mix(seen, dark, cavern);
	}
	seen = edge_shade(seen, ray, far);
	seen *= eye_opens;
	float corner = length((uv - 0.5) * vec2(1.0, VIEWPORT_SIZE.y / VIEWPORT_SIZE.x) * 1.6);
	seen *= 1.0 - (0.16 + 0.75 * need * (0.75 + 0.25 * sin(t * 5.2))) * smoothstep(0.35 - need * 0.2, 0.95, corner);
	vec3 brim = mix(seen, water_glow * daylight * 1.3 + sunlight * daylight * 0.25, lip * 0.55);
	ALBEDO = clamp(mix(brim, seen, 1.0 - lip), vec3(0.0), vec3(12.0));
	ALPHA = max(wet, lip * 0.8);
}
