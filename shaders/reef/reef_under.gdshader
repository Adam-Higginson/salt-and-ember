// The sea's surface from underneath (#1143), drawn over the same mesh as the top, so the two
// always agree. Light bends as it leaves: straight up you look out through a bright round window
// at the real sky and jetty, and past about 49 degrees it is a mirror of the reef's own light.
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/reef/reef_optics.gdshaderinc"
#include "res://shaders/reef/reef_waves.gdshaderinc"

uniform sampler2D picture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D distances : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D detail_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float eye_opens = 1.0;
// How far the eye is under the water, in metres: less than 0 above it.
uniform float eye_below = 1.0;
uniform float ripple = 0.34;
uniform vec3 sky_glow : source_color = vec3(0.7, 0.6, 0.7);
// The sky's own colours, for where the bent look goes off the edge of the picture.
uniform vec3 sky_top : source_color = vec3(0.17, 0.2, 0.5);
uniform vec3 sky_high : source_color = vec3(0.3, 0.3, 0.6);
uniform vec3 sky_mid : source_color = vec3(0.5, 0.4, 0.6);
uniform vec3 sky_low : source_color = vec3(1.0, 0.6, 0.4);
uniform vec3 sun_above = vec3(-0.37, 0.25, -0.9);
const int RINGS = 12;
uniform vec4 swim_rings[RINGS];

varying vec3 v_spot;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float left = waves_left(world.xz) * COLOR.a;
	vec3 moved = vec3(0.0);
	for (int i = 0; i < wave_count; i++) {
		float phase = wave_a[i].z * (dot(wave_a[i].xy, world.xz) - wave_a[i].w * wave_time);
		float tall = wave_b[i].x * left;
		moved += vec3(wave_a[i].x * wave_b[i].y * tall * cos(phase), tall * sin(phase),
				wave_a[i].y * wave_b[i].y * tall * cos(phase));
	}
	Surf rolling = surf_at(world.xz);
	moved += vec3(rolling.way.x * rolling.lean, rolling.level, rolling.way.y * rolling.lean);
	VERTEX += moved;
	v_spot = world + moved;
}

vec2 rings_at(vec2 spot) {
	vec2 tilt = vec2(0.0);
	for (int i = 0; i < RINGS; i++) {
		if (swim_rings[i].w <= 0.0) {
			continue;
		}
		vec2 away = spot - swim_rings[i].xy;
		float out_by = length(away);
		float age = swim_rings[i].z;
		float edge = out_by - age * 1.7;
		tilt += away / max(out_by, 0.05) * sin(edge * 9.0) * exp(-edge * edge * 5.0)
				* swim_rings[i].w * exp(-age * 1.5) * 0.5;
	}
	return tilt;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 sight = normalize(v_spot - eye);
	float far = distance(v_spot, eye);
	// With the eye at the line, the lens says which pixels are under: only they see this.
	float wet = 1.0;
	if (abs(eye_below) < 0.2) {
		wet = smoothstep(-0.002, 0.002, lens_under(eye, sight, VIEW.z));
		if (wet <= 0.0) {
			discard;
		}
	}
	vec3 shape = surface_shape(v_spot.xz);
	vec2 uv = v_spot.xz * 0.16;
	vec2 small = (texture(detail_a, uv + vec2(0.026, 0.017) * TIME).xy
			+ texture(detail_b, uv * 1.9 - vec2(0.021, 0.028) * TIME).xy) - 1.0;
	float near = 1.0 / (1.0 + far * 0.05);
	// Far off a pixel holds many waves: their average is flat, and flat is a mirror.
	float calm = 1.0 - 0.8 * smoothstep(7.0, 28.0, far);
	vec2 tilt = shape.yz * calm + small * ripple * near + rings_at(v_spot.xz);
	// With your eyes just under it a small tilt is a great swoop: it settles as you go down.
	tilt *= mix(0.15, 1.0, smoothstep(0.3, 2.6, v_spot.y - eye.y));
	vec3 up = normalize(vec3(-tilt.x, 1.0, -tilt.y));
	float square_on = max(dot(up, sight), 0.0);
	vec3 leaves = refract(sight, -up, 1.333);
	float window = 1.0 - 1.777 * (1.0 - square_on * square_on);
	float through = smoothstep(-0.02, 0.10, window);
	// How much light bounces back even inside the window.
	float bounce = 0.02 + 0.98 * pow(1.0 - clamp(sqrt(max(window, 0.0)), 0.0, 1.0), 5.0);
	through *= (1.0 - bounce) * (1.0 - smoothstep(16.0, 40.0, far));
	// Out through it: what is really up there, moved by how far the light bent.
	vec4 toward = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_spot + leaves * 14.0, 1.0);
	vec2 seen_at = toward.xy / max(toward.w, 0.001) * 0.5 + 0.5;
	vec2 inside = clamp(seen_at, vec2(0.003), vec2(0.997));
	vec3 out_there = textureLod(picture, inside, 0.8).rgb;
	float off = smoothstep(0.0, 0.03, length(seen_at - inside));
	float beyond = textureLod(distances, inside, 0.0).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(inside * 2.0 - 1.0, max(beyond, 0.000001), 1.0);
	vec3 there = (INV_VIEW_MATRIX * vec4(back.xyz / back.w, 1.0)).xyz;
	// The bent look can land on something under the water: that isn't up there.
	off = max(off, beyond > 0.0 && there.y < shape.x - 0.2 ? 1.0 : 0.0);
	float lifted = max(leaves.y, 0.0);
	vec3 painted = mix(sky_low, sky_mid, smoothstep(0.0, 0.14, lifted));
	painted = mix(painted, sky_high, smoothstep(0.12, 0.45, lifted));
	painted = mix(painted, sky_top, smoothstep(0.4, 1.0, lifted));
	vec2 edge = smoothstep(vec2(0.5), vec2(0.30), abs(seen_at - 0.5));
	off = max(off, 1.0 - edge.x * edge.y);
	vec3 sky = mix(out_there * 1.15, painted, off);
	float sun = max(dot(leaves, normalize(sun_above)), 0.0);
	sky += sunlight * daylight * (pow(sun, 40.0) * 2.4 + pow(sun, 7.0) * 0.35);
	// The rim, where the whole horizon is squeezed into a ring.
	sky += (sky_glow + sunlight * 0.6) * daylight * through * (1.0 - smoothstep(0.0, 0.24, window)) * 0.5;
	// The mirror: the reef's own light looking back down.
	vec3 down = reflect(sight, -up);
	down.y = -abs(down.y);
	vec3 below = haze(vec3(v_spot.x, -0.05, v_spot.z), down, 60.0);
	float net = caustics_at(vec3(v_spot.x, -2.0, v_spot.z), TIME, 1.0 + far * 0.05);
	below += sunlight * water_glow * daylight * net * 0.30 * near * smoothstep(0.4, 2.2, v_spot.y - eye.y);
	vec3 colour = mix(below, sky, through);
	// A wave breaking overhead: a cloud of churned bubbles rolls by, lit from above, ragged at
	// its edges and thinning behind.
	Surf rolling = surf_at(v_spot.xz);
	if (rolling.broken > 0.01) {
		vec2 churns = v_spot.xz * 0.33 - rolling.way * TIME * 0.35;
		float torn = texture(detail_a, churns).x * 0.6 + texture(detail_b, churns * 2.7 + 0.3).y * 0.4;
		float cloud = smoothstep(-rolling.front * 1.7, -rolling.front * 0.4, rolling.behind)
				* (1.0 - smoothstep(0.2, 4.0, rolling.behind))
				* rolling.broken * smoothstep(0.08, 0.3, rolling.tall);
		float thick = smoothstep(0.38, 0.75, cloud + (torn - 0.5) * 2.2 * step(0.01, cloud));
		vec3 bubbles = (sunlight * 0.45 + vec3(0.30, 0.48, 0.52)) * daylight
				* mix(0.45, 1.0, smoothstep(0.38, 0.62, torn));
		colour = mix(colour, bubbles, thick * 0.9);
	}
	vec3 from = vec3(eye.x, min(eye.y - v_spot.y, -0.001), eye.z);
	colour *= exp(-(soak + murk) * far);
	colour = edge_shade(colour, sight, far);
	// The haze between and the shafts in it are the lens's, already there: this only adds to them.
	ALBEDO = colour * eye_opens * wet;
}
