// A fire with real depth: the box it's drawn on is only a window, and each view
// ray steps through it, gathering flame from rising 3D noise. So its tongues
// pass in front of one another as you walk round it. The heat is cut into a few
// soft bands, as the painted sky cuts its clouds. Used for the great lantern and
// the galley stove (great_lantern_relit.gd). Stand the box's middle half its
// height above the burner; don't turn or scale it.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_front,
		shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D noise : filter_linear, repeat_enable;
// The box, in metres.
uniform vec3 room = vec3(2.0, 3.0, 2.0);
// How well it burns: 0 is out, 1 burning well, more is a flare.
instance uniform float power = 1.0;
uniform float speed = 1.0;
// Metres of flame to one repeat of the noise: smaller is a finer fire.
uniform float coarse = 1.6;
// 0 gathers to one tall point; 1 is a row of separate tongues.
uniform float ragged : hint_range(0.0, 1.0) = 0.0;
uniform float thick = 7.0;
uniform float glow = 1.15;
uniform int steps : hint_range(8, 48) = 24;
uniform float bands : hint_range(2.0, 8.0) = 4.0;
uniform vec4 heart : source_color = vec4(1.0, 0.87, 0.45, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.57, 0.09, 1.0);
uniform vec4 outer : source_color = vec4(1.0, 0.27, 0.03, 1.0);
uniform vec4 tips : source_color = vec4(0.72, 0.09, 0.03, 1.0);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// How deep inside the flame a spot is: 0 at its edge, about 1 at its heart.
float flame_at(vec3 p, float t, float high) {
	vec2 q = p.xz / (room.xz * 0.5);
	float h = p.y / high;
	// Nothing burns out here, so don't look: most of the box is empty air.
	vec2 off = abs(q);
	float wall = max(off.x, off.y);
	if (wall > 0.98 || h > 1.25) {
		return 0.0;
	}
	vec3 n = p / coarse;
	float up = n.y;
	// The whole body leans and wanders, more towards the top.
	vec2 wander = texture(noise, vec3(0.13, h * 0.35 - t * 0.33, 0.71)).rg - 0.5;
	wander.y = texture(noise, vec3(0.63, h * 0.35 - t * 0.29, 0.21)).r - 0.5;
	q += wander * h * 1.15;
	// Long tongues, then the licks that tear their edges.
	float tongue = texture(noise, vec3(n.x * 0.95, n.y * 0.33 - t * 0.5, n.z * 0.95)).r;
	h /= mix(1.0, 0.3 + 1.25 * tongue, 0.35 + 0.6 * ragged);
	float round_ = mix(mix(0.4, 0.62, ragged), 1.0, smoothstep(0.02, 0.3, h)) * pow(clamp(1.0 - h, 0.0, 1.0), mix(0.8, 0.55, ragged));
	round_ *= 0.5 + 0.75 * tongue;
	float inside = 1.0 - length(q) / max(round_ * 0.92, 0.001);
	float torn = 0.55 + 1.25 * h;
	if (inside + 0.5 * torn < 0.0) {
		return 0.0;  // no lick could reach this far out
	}
	float lick = texture(noise, vec3(n.x * 2.1, up * 0.8 - t * 1.25, n.z * 2.1) + 0.37).r;
	return inside + (lick - 0.5) * torn - smoothstep(0.75, 1.05, h)
			- smoothstep(0.68, 0.98, wall) * 1.4;
}

vec3 heat_colour(float heat) {
	vec3 c = mix(tips.rgb, outer.rgb, smoothstep(0.0, 0.28, heat));
	c = mix(c, body.rgb, smoothstep(0.26, 0.56, heat));
	return mix(c, heart.rgb, smoothstep(0.58, 0.95, heat));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - (MODEL_MATRIX[3].xyz - vec3(0.0, room.y * 0.5, 0.0));
	vec3 ray = normalize(place - CAMERA_POSITION_WORLD);
	vec3 low = vec3(-room.x * 0.5, 0.0, -room.z * 0.5);
	vec3 a = (low - eye) / ray;
	vec3 b = (low + room - eye) / ray;
	vec3 near = min(a, b);
	vec3 far = max(a, b);
	float from = max(max(near.x, max(near.y, near.z)), 0.05);
	float to = min(far.x, min(far.y, far.z));
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	to = min(to, length(behind.xyz / behind.w));
	if (to <= from || power <= 0.0) {
		discard;
	}
	float high = room.y * 0.78 * mix(0.16, 1.0, min(power, 1.0)) * max(power, 1.0);
	float t = TIME * speed;
	float stride = (to - from) / float(steps);
	// A little unevenness hides the steps, and holds still on the screen.
	float at = from + stride * fract(52.98 * fract(dot(floor(FRAGCOORD.xy), vec2(0.0671, 0.00584))));
	float through = 1.0;
	vec3 light = vec3(0.0);
	float narrow = mix(2.6, 1.0, smoothstep(0.0, 0.7, power));
	for (int i = 0; i < steps; i++) {
		vec3 p = eye + ray * at;
		p.xz *= narrow;
		at += stride;
		float inside = flame_at(p, t, high);
		if (inside <= 0.0) {
			continue;
		}
		float h = p.y / high;
		float heat = clamp(inside * 1.15 + 0.27 - h * 0.42, 0.0, 0.999);
		// Painted: a few soft steps of heat.
		float x = heat * bands;
		heat = (floor(x) + smoothstep(0.25, 0.75, fract(x))) / bands;
		float there = smoothstep(0.0, 0.1, inside) * smoothstep(0.0, 0.05, h);
		float covers = 1.0 - exp(-there * thick / room.x * 2.0 * stride * (0.6 + heat));
		vec3 colour = heat_colour(heat);
		// Blue where it leaves the wick.
		colour = mix(vec3(0.16, 0.28, 0.95), colour, smoothstep(0.02, 0.1, h + inside * 0.12));
		light += through * covers * colour * (0.75 + heat * glow);
		through *= 1.0 - covers;
		if (through < 0.03) {
			break;
		}
	}
	ALBEDO = light;
	ALPHA = 1.0 - through;
}
