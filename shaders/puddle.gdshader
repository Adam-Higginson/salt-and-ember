// A puddle on the home island's lanes (#747), laid on the ground by
// IslandPuddles. It fills from the patch's low spots outwards as [fill] rises:
// COLOR.r is how far a corner lies below the ground round it (0.5 level),
// COLOR.g how far it is from the patch's middle, COLOR.b the puddle's own
// number. The water is dark and nearly a mirror, so the sky and the lamps lie
// in it, the lamps drawn out into streaks towards the eye; while it rains,
// drops ring it, as on the sea. Round it the ground is damp: darker, a little
// glossy, fading out.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

#include "res://shaders/rain_rings.gdshaderinc"

uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform vec4 water_colour : source_color = vec4(0.02, 0.025, 0.035, 1.0);
uniform vec4 damp_colour : source_color = vec4(0.03, 0.025, 0.02, 1.0);
// How see-through the water and the damp rim are at most.
uniform float water_cover : hint_range(0.0, 1.0) = 0.88;
uniform float damp_cover : hint_range(0.0, 1.0) = 0.55;
// How smooth the water is: lower, the sharper the lamps lie in it.
uniform float water_roughness : hint_range(0.0, 1.0) = 0.07;
// The rain's rings: how far apart (metres), how much they tilt the water,
// and how strongly their pale line is painted.
uniform float ring_size = 0.3;
uniform float ring_tilt : hint_range(0.0, 2.0) = 0.6;
uniform float ring_paint : hint_range(0.0, 1.0) = 0.5;
uniform vec4 ring_colour : source_color = vec4(0.55, 0.62, 0.7, 1.0);
// The lamps the water mirrors, set by IslandPuddles: where each is (xyz) and
// how bright its flame burns (w), and its colour. How bright their streaks
// are, how narrow across and how long towards the eye (as slopes).
#define LAMP_LIMIT 16
uniform vec4 lamp_spot[LAMP_LIMIT];
uniform vec4 lamp_colour[LAMP_LIMIT];
uniform float lamp_shine = 0.9;
// The dark night the water mirrors, under the lamps.
uniform vec4 mirror_colour : source_color = vec4(0.02, 0.03, 0.06, 1.0);
uniform float streak_width = 0.05;
uniform float streak_length = 1.1;

varying vec2 ground;
varying vec3 shape;
varying vec3 world;


float puddle_hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743);
}


// A soft value noise, for the edge's wander.
float puddle_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(puddle_hash(i), puddle_hash(i + vec2(1.0, 0.0)), u.x),
			mix(puddle_hash(i + vec2(0.0, 1.0)), puddle_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}


void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ground = world.xz;
	shape = COLOR.rgb;
}


void fragment() {
	// Big lobes give the shore its fingers and dry dents, small ones its ragged edge.
	float wander = puddle_noise(ground * 1.1 + shape.b * 31.0) * 0.65
			+ puddle_noise(ground * 3.7 - shape.b * 17.0) * 0.35;
	// High where water would gather: low in the ground, near the middle.
	float gathers = (shape.r - 0.5) * 2.2 + (1.0 - shape.g) * 0.8 + (wander - 0.5) * 1.5;
	float level = mix(1.05, -0.2, fill);
	// A soft shore, not a cut edge.
	float water = smoothstep(level, level + 0.22, gathers) * smoothstep(1.0, 0.8, shape.g);
	float damp = smoothstep(level - 0.9, level, gathers) * smoothstep(1.0, 0.5, shape.g)
			* (1.0 - water) * smoothstep(0.0, 0.3, fill)
			* mix(0.35, 1.0, puddle_noise(ground * 6.0 + shape.b * 7.0));
	if (water + damp < 0.004) {
		discard;
	}
	vec2 slope = vec2(0.0);
	float marks = 0.0;
	float raining = clamp(rain, 0.0, 1.0);
	// Further off a ring is too fine to see: the water only goes duller.
	float far = smoothstep(8.0, 30.0, distance(world, CAMERA_POSITION_WORLD));
	if (raining > 0.0 && far < 1.0) {
		// Most rings where the water stands deepest.
		float deep = mix(0.45, 1.0, smoothstep(level + 0.1, level + 0.8, gathers));
		slope = rain_ring_slope(ground, 1.0 / ring_size, 0.8) * ring_tilt * raining * (1.0 - far * 0.8);
		marks = rain_ring_line(ground, ring_size, raining * deep) * ring_paint * raining * (1.0 - far);
	}
	vec3 bent = normalize(vec3(-slope.x * 0.3, 1.0, -slope.y * 0.3));
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	// The ground right at the shore is the darkest and wettest of the damp.
	float shore = smoothstep(level - 0.35, level, gathers) * (1.0 - water);
	ALBEDO = mix(damp_colour.rgb * (1.0 - 0.5 * shore), water_colour.rgb, water);
	ROUGHNESS = mix(mix(0.35, 0.2, shore), water_roughness + far * raining * 0.15, water);
	// Little of the bright sky: at night the water mirrors the dark, and the
	// lamps (below) are what shine in it.
	SPECULAR = mix(0.3, 0.12, water);
	METALLIC = 0.0;
	EMISSION = ring_colour.rgb * marks * water * 0.35;
	// Each lamp lies in the water as a streak drawn out towards the eye: the
	// view bounced off the (rippled) water is set against the way to the lamp,
	// with little room across and a lot along.
	vec3 seen = reflect(normalize(world - CAMERA_POSITION_WORLD), bent);
	// The streak wobbles side to side and breaks into pieces as the water moves.
	float sway = (puddle_noise(ground * 2.2 + vec2(TIME * 0.7, 0.0)) - 0.5) * 0.09
			* (0.4 + raining);
	float broken = mix(1.0, smoothstep(0.25, 0.6, puddle_noise(ground * 5.0 + vec2(0.0, TIME * 1.3))),
			0.4 + 0.5 * raining);
	vec3 lit = vec3(0.0);
	vec3 warm = vec3(0.0);
	for (int i = 0; i < LAMP_LIMIT; i++) {
		float burning = lamp_spot[i].w;
		if (burning <= 0.0) {
			continue;
		}
		vec3 to_lamp = lamp_spot[i].xyz - world;
		float far = length(to_lamp);
		if (far > 30.0) {
			continue;
		}
		vec3 toward = to_lamp / far;
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), toward + vec3(0.0001, 0.0, 0.0)));
		vec3 rise = normalize(cross(toward, side));
		float across = (dot(seen, side) + sway) / streak_width;
		float along = dot(seen, rise) / streak_length;
		float glint = exp(-across * across - along * along) * step(0.0, dot(seen, toward));
		// A lamp near by warms the water round its reflection too.
		warm += lamp_colour[i].rgb * exp(-across * across * 0.02 - along * along * 0.3)
				* burning / (1.0 + far * far * 0.04);
		lit += lamp_colour[i].rgb * glint * broken * burning / (1.0 + far * far * 0.01);
	}
	float bright = max(lit.r, max(lit.g, lit.b));
	// In a few flat painted steps, as on the sea.
	float stepped = floor(bright * 3.0) / 3.0 + smoothstep(0.3, 0.7, fract(bright * 3.0)) / 3.0;
	// Its own colour, deepened, so it reads as the lamp's gold rather than white.
	vec3 hue = lit / max(bright, 0.0001);
	EMISSION += hue * hue * min(stepped, 1.3) * lamp_shine * water;
	// The night mirrored: a deep blue the lamps' glow warms, seen from any angle.
	EMISSION += (mirror_colour.rgb + warm * warm * 0.25) * water;
	ALPHA = max(max(water * water_cover, (damp + shore * 0.4) * damp_cover),
			min(bright, 1.0) * water);
}
