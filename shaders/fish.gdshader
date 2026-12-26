// A small fish (see FishShoal): dark along the back, silver underneath,
// wagging its tail as it swims. UV.x runs from its nose (0) to its tail (1).
shader_type spatial;
render_mode cull_disabled;

uniform vec4 back_color : source_color = vec4(0.1, 0.17, 0.22, 1.0);
uniform vec4 belly_color : source_color = vec4(0.62, 0.72, 0.74, 1.0);
// How far the tail swings, as a part of the fish's length, and how fast.
uniform float wag = 0.12;
uniform float wag_speed = 11.0;
// A little light of their own, so fish seen through dark water still read
// (the sea's shoals, SeaShoal). 0 is none (the cove's).
uniform float glow : hint_range(0.0, 1.0) = 0.0;

// Whether this one is in the net's ring (see Shoal.light), in its custom data.
varying float lit;

void vertex() {
	lit = INSTANCE_CUSTOM.r;
	// A travelling bend speeds up and coasts. The nose stays nearly still.
	float beat = float(INSTANCE_ID) * 1.7;
	float pulse = sin(TIME * 2.1 + beat);
	float phase = TIME * wag_speed + beat + 0.9 * pulse - UV.x * 5.0;
	float swing = wag * (0.84 + 0.16 * pulse);
	VERTEX.x += sin(phase) * swing * UV.x * UV.x;
	// Tilt the normals with the bend so the silver flashes travel too.
	float slope = swing * UV.x * (2.0 * sin(phase) - 5.0 * UV.x * cos(phase));
	NORMAL = normalize(vec3(NORMAL.xy, NORMAL.z - slope * NORMAL.x));
}

void fragment() {
	float y = UV.y - 0.5;
	vec3 flank = mix(belly_color.rgb, back_color.rgb, smoothstep(-0.04, 0.075, y));
	// A fine bright lateral line, dark gill and amber-ringed eye.
	float line = 1.0 - smoothstep(0.003, 0.012, abs(y - 0.01));
	flank = mix(flank, belly_color.rgb, line * smoothstep(0.17, 0.24, UV.x) * 0.85);
	float gill = abs(UV.x - 0.195 + 5.0 * y * y);
	flank *= 0.74 + 0.26 * smoothstep(0.002, 0.01, gill);
	float eye = length(vec2(UV.x - 0.105, y - 0.015));
	flank = mix(vec3(0.95, 0.69, 0.25), flank, smoothstep(0.022, 0.028, eye));
	ALBEDO = mix(vec3(0.009, 0.018, 0.03), flank, smoothstep(0.013, 0.018, eye));
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.86, 0.55), lit * 0.5);
	EMISSION = ALBEDO * max(glow, lit * 0.7);
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
}
