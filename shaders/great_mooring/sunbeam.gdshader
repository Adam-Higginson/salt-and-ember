// Broken daylight scattered by water mist in the wheel pit.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 colour : source_color = vec4(0.6, 0.78, 1.0, 1.0);
// How bright a shaft is at the top, at the height of a flash.
uniform float energy = 0.22;
// How quickly it fades on the way down: higher fades sooner.
uniform float fade = 1.3;
// How far in from its sides a shaft starts to show.
uniform float soft = 4.1;
// How bright the lightning is right now, 0 to 1.
uniform float flash = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	// Soft at the sides: full where the tube faces you, nothing at its edge.
	float facing = pow(abs(dot(NORMAL, VIEW)), soft);
	// UV.y runs from the top of the tube (0) to the bottom (1).
	// And nothing at all at either end, so the tube's rims never show.
	float down = pow(max(1.0 - UV.y, 0.0), fade) * smoothstep(0.0, 0.06, UV.y);
	// Faint streaks running down it, drifting.
	float across = UV.x * 60.0;
	float streaks = 0.38 + 0.74 * noise(vec2(across, UV.y * 1.5 - TIME * 0.04));
	streaks *= 0.68 + 0.54 * noise(vec2(across * 0.21, UV.y * 2.1));
	float pollen = noise(vec2(across * 4.1 + TIME*0.3, UV.y * 227.0 - TIME * 0.6));
	streaks += smoothstep(.91, .965, pollen)*3.6;
	// A shaft right in front of the camera (or one it's passing through)
	// would white the picture out, so it thins to nothing close up.
	float close_up = smoothstep(2.5, 10.0, -VERTEX.z);
	ALBEDO = colour.rgb * flash * energy * facing * down * streaks * close_up;
}
