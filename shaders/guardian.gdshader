shader_type spatial;
render_mode unshaded, fog_disabled;

// The four curved panes share one local coordinate system in Blender units.
// Only the front mesh has an offset, since its origin is the hinge.
instance uniform vec3 hinge = vec3(0.0);
uniform float seed = 0.0;
uniform float strength = 1.0;
uniform float swell = 1.0;
// How near he is to going out: smoked glass, and a scrap of blue on an ember.
uniform float dying : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lean;
uniform float clarity : hint_range(0.0, 1.0) = 0.52;
uniform float fog;
uniform float streaks;
uniform float crack;
uniform vec3 shape = vec3(1.0, 1.0, 0.0);
uniform float lift;
uniform float curve;
uniform vec2 gaze;
uniform float opening;
varying vec3 pos;
varying vec3 camera;

#include "res://shaders/pane_rain.gdshaderinc"

void vertex() {
	pos = VERTEX + hinge;
	camera = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz + hinge;
}

float ink(float distance_to_edge, float pixel) {
	return 1.0 - smoothstep(-pixel, pixel, distance_to_edge);
}

// Draw a mirrored pair on the curved surface. The lids slide over the irises
// instead of squeezing the pupils as he blinks.
vec3 portrait(vec3 glass, float angle, float y, float pixel, vec3 tint, out float mask) {
	float side = sign(angle);
	float width = 0.215 * min(shape.x, 1.36);
	float x = (abs(angle) - 0.377) / width;
	float h = y + 0.17 - lift - 0.19 * x * shape.z - curve * (0.45 - x*x);
	vec2 q = vec2(x, h / max(0.043, 0.26 * shape.y));
	float edge = (length(q) - 1.0) * min(width, max(0.043, 0.26 * shape.y));
	// On smoked glass his lids are the only thing the light still catches.
	vec3 brown = mix(vec3(0.033, 0.007, 0.003), tint * 0.8 + 0.1, dying * (1.0 - smoothstep(0.34, 0.68, shape.y)));
	vec3 white = mix(tint, vec3(1.0), mix(0.22, 0.62, dying)) * (1.08 + 0.35 * strength - 0.4 * q.y)
			* (1.0 - 0.5 * dying);
	vec2 pupil = vec2(x * width * side, h) - gaze;
	float iris = length(pupil * vec2(1.0, 0.76));
	vec3 eye = mix(white, mix(vec3(0.36, 0.096, 0.014), brown,
			smoothstep(-0.12, 0.02, pupil.y)), ink(iris - 0.138, pixel));
	float sparkle = length(pupil - vec2(-0.045, 0.073));
	eye += vec3(2.4, 2.0, 1.5) * ink(sparkle - 0.033, pixel);
	eye += vec3(1.0, 0.72, 0.3) * ink(length(pupil - vec2(0.055, -0.04)) - 0.014, pixel);
	float inside = ink(edge + 0.019 + 0.014 * q.y, pixel) * smoothstep(0.34, 0.68, shape.y);
	mask = ink(edge, pixel);
	return mix(glass, mix(brown, eye, inside), mask);
}

// A tapered chain of overlapping flame segments. Project each segment
// onto the plane facing the viewer, so a thin tip cannot fall between samples.
float fire(vec3 ray, float t, float pixel) {
	float height = (0.5 + 1.1 * strength) * max(0.01, swell);
	height *= 1.0 + (0.12 - 0.085 * strength) * sin(5.1*t + sin(8.0*t));
	// Going out, it sinks when you least expect it, and only just comes back.
	float dip = sin(1.7*TIME) * sin(2.9*TIME + 1.3) * sin(0.73*TIME + 0.4);
	height *= mix(1.0, 0.5 - 0.34 * smoothstep(0.12, 0.5, dip), dying);
	vec3 start = vec3(0.0, -1.12, 0.0) - pos;
	start -= ray * dot(start, ray);
	float heat = 0.0;
	float radius = 0.12;
	int steps = pixel > 0.038 ? 6 : 14;
	for (int i = 1; i <= steps; i++) {
		float u = float(i) / float(steps);
		vec2 curl = vec2(sin(10.0*u - t*2.3), cos(7.0*u - t*2.0)) * (0.04 + u*0.105);
		curl += 0.023 * sin(vec2(23.0, 17.0)*u - 4.3*t);
		vec2 centre = curl - lean.xz * u * 0.59;
		vec3 end = vec3(centre.x, -1.12 + height*u, centre.y) - pos;
		end -= ray * dot(end, ray);
		vec3 segment = end - start;
		float along = clamp(-dot(start, segment) / max(dot(segment, segment), 0.00001), 0.0, 1.0);
		float next_radius = (0.124 + 0.195 * exp(-64.0*(u-0.145)*(u-0.145)))
				* sqrt(1.0-u) * (0.6 + 0.4 * strength);
		float width = mix(radius, next_radius, along);
		float d = length(start + segment * along);
		heat = max(heat, (width - d) / max(width, pixel));
		start = end;
		radius = next_radius;
	}
	return heat * smoothstep(0.0, 0.1, swell);
}

void fragment() {
	float t = TIME * (1.7 - 0.7*strength) + seed*31.0;
	vec3 ray = normalize(pos - camera);
	float angle = atan(pos.x, pos.z);
	float up = clamp((pos.y + 1.11) / 1.65, 0.0, 1.0);
	float pixel = clamp(length(fwidth(pos)) * 0.48, 0.001, 0.11);
	// Half way between the two is lilac, so a failing flame goes all the way to blue.
	float warm = smoothstep(0.08, 0.55, strength) * (1.0 - smoothstep(0.1, 0.5, dying));
	vec3 tint = mix(vec3(0.13, 0.51, 1.0), vec3(1.0, 0.26, 0.018), warm);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float energy = (0.28 + strength * 0.84) * (1.0 + 0.055*sin(t*5.0));
	vec3 colour = tint * energy * (1.12 - 0.97*up*up);
	// Smoke on the glass, thickest at the top, with hardly any light behind it.
	vec3 smoke = vec3(0.030, 0.032, 0.042) + tint * 0.06 * (1.0 - up);
	colour = mix(colour, smoke, 0.9 * dying);
	colour += tint * 0.38 * rim * (1.0 - 0.75 * dying) + 0.016;
	// Keep a clear view into the fire when the door swings away.
	bool front = abs(angle) < 0.79;
	if (front) {
		colour *= 1.0 - 0.6 * opening;
	}
	// Bow the ray at the edges of the glass and let hot air ripple above the wick.
	vec2 distortion = 0.014 * sin(vec2(19.0, 13.0) * up - 3.3*t) * strength;
	vec3 bent = normalize(ray - vec3(pos.x, 0.0, pos.z)*0.115
			+ vec3(distortion.x, 0.0, distortion.y));
	float heat = fire(bent, t, pixel);
	colour += tint * (0.94 + strength * 0.73) * smoothstep(0.0, 0.17, heat);
	colour += mix(tint, vec3(1.0), mix(0.42, 0.06, sqrt(dying))) * mix(2.25, 0.55, sqrt(dying))
			* smoothstep(0.32, 0.7, heat);
	float hearth = exp(-4.0 * (pos.y+0.83)*(pos.y+0.83));
	colour += tint * hearth * energy * 0.42 * (1.0 - 0.8 * dying);
	// The last of the ember, low on the wick inside the blue.
	colour += vec3(1.7, 0.42, 0.05) * smoothstep(0.45, 0.85, heat) * dying
			* (1.0 - smoothstep(-1.05, -0.72, pos.y)) * 1.5;
	float reflection = dot(reflect(-VIEW, NORMAL), normalize(vec3(0.72, 0.48, 0.51)));
	colour += vec3(0.7, 0.48, 0.29) * smoothstep(0.984, 0.999, reflection)
			* smoothstep(0.55, 0.9, up) * (1.0 - opening);
	// The spirit stays behind the door. The weather belongs on its glass.
	float pane = front ? 1.0 - smoothstep(0.0, 0.13, opening) : 1.0;
	colour = mix(colour, mix(tint, vec3(1.0), 0.62), 0.72 * fog * pane);
	// Let the scene show through between the eyes and around the flame.
	// Reflections, condensation and the thick rim catch more of the light.
	float opaque = max(smoothstep(0.0, 0.18, heat), dying * mix(0.5, 0.86, up));
	opaque = max(opaque, smoothstep(0.983, 1.0, reflection) * smoothstep(0.55, 0.9, up));
	opaque = max(opaque, max(rim, 0.92 * fog) * pane);
	if (front) {
		float eyes;
		colour = portrait(colour, angle, pos.y, pixel, tint, eyes);
		opaque = max(opaque, eyes);
		colour *= 1.0 - crack * pane * ink(abs(angle - 0.08*sin(up*21.0)) - 0.012, pixel)
				* step(0.48, up);
	}
	if (streaks > 0.0) {
		vec3 wet = rain_on_glass(vec2(angle*0.64, up), seed, 1.0, TIME) * streaks * pane;
		opaque = max(opaque, wet.x);
		colour = colour * (1.0 - 0.22 * wet.z) + tint * wet.x * 0.18 + wet.y;
	}
	ALBEDO = colour;
	float transmission = mix(clarity, 0.88, front ? opening : 0.0);
	// Times what is there already: that is his own fade, for the camera (camera_rig.gd).
	ALPHA *= 1.0 - transmission * (1.0 - opaque);
}
