// A glowing jellyfish. It's drawn solid, so the painted finish covers it (the
// finish is laid before anything see-through); the water it should let through
// is worked out instead, from the same sums as the backdrop.
// The bell squeezes fast and opens slowly, and the squeeze runs from crown to
// rim and on down the arms. UV.x is how far from the crown, UV.y the part:
// 0 bell, 0.12 its underside, 0.5 arms, 1 tentacles.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://shaders/deep_sea.gdshaderinc"

uniform float pace = 0.32;
uniform float glow = 1.0;
uniform float trail_reach = 1.7;

varying vec3 at;
varying vec3 way_out;
varying float squeeze;
varying float beat;

float pulse(float t) {
	t = fract(t);
	return smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.2, 0.95, t));
}

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	beat = fract(sin(dot(floor(home * 0.1), vec3(12.99, 78.23, 37.7))) * 4375.85);
	float time = TIME * pace + beat;
	if (UV.y < 0.3) {
		squeeze = pulse(time - UV.x * 0.16);
		float rim = UV.x * UV.x;
		VERTEX.xz *= 1.0 + (0.10 - 0.34 * squeeze) * rim;
		VERTEX.y += squeeze * 0.07 - rim * squeeze * 0.09;
	} else {
		float along = UV.x;
		squeeze = pulse(time - 0.16 - along * 0.55);
		VERTEX.xz *= 1.0 + (0.10 - 0.34 * pulse(time - 0.16)) * (1.0 - along) + squeeze * 0.12 * along;
		VERTEX.y += pulse(time) * 0.07 * (1.0 - along);
		float wave = TIME * 0.9 + beat * TAU - along * 5.0;
		float loose = along * along * trail_reach * 0.13;
		VERTEX.x += sin(wave + VERTEX.z * 3.0) * loose;
		VERTEX.z += cos(wave * 0.83 + VERTEX.x * 3.0) * loose;
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way_out = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 sight = normalize(at - CAMERA_POSITION_WORLD);
	float face_on = abs(dot(normalize(way_out), sight));
	float dab = brushed(at * 4.0);
	vec3 water = deep_water(sight, CAMERA_POSITION_WORLD);
	vec3 paint = COLOR.rgb;
	float body;
	vec3 light;
	if (UV.y < 0.3) {
		// Thin skin: clear where you look straight through it, thick at its edge.
		float edge = pow(1.0 - face_on, 1.7);
		float heart = smoothstep(0.55, 0.05, UV.x) * (0.55 + 0.45 * dab);
		float hem = smoothstep(0.86, 0.98, UV.x);
		body = clamp(0.26 + edge * 0.75 + heart * 0.45 + hem * 0.5, 0.0, 1.0);
		light = paint * (0.30 + edge * 0.95 + heart * 0.8 + hem * 0.9) * (0.85 + squeeze * 1.5);
	} else {
		body = mix(0.85, 0.35, UV.x);
		light = paint * (0.5 + squeeze * 1.8) * mix(1.0, 0.45, UV.x) * (0.7 + dab * 0.5);
	}
	float far = distance(at, spirit.xyz);
	light += paint * spirit_colour * spirit.w * 1.6 / (1.0 + far * far * 0.4);
	// It makes its own light, so it shows further off than anything it lights.
	float seen = glow_through(distance(at, CAMERA_POSITION_WORLD));
	ALBEDO = mix(water, light * glow, body * seen);
}
