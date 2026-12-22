shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Storm light coming in under a shut door and across the boards, with whoever
// is standing outside cutting two long shadows out of it (#834).
// v = 0 is at the door and v = 1 is deep in the room; u runs across.

uniform float brightness = 0.1;
uniform float feet : hint_range(0.0, 1.0) = 0.0;
// How far whoever it is has shifted their weight, in widths of this sheet.
uniform float shuffle = 0.0;
uniform vec3 colour : source_color = vec3(0.58, 0.75, 1.0);

float foot(float u, float v, float at) {
	// The shadow spreads and softens as it leaves the door.
	float centre = 0.5 + (at - 0.5) * (1.0 + v * 0.9);
	float width = 0.021 + v * 0.03;
	float soft = 0.006 + v * 0.05;
	return 1.0 - smoothstep(width, width + soft, abs(u - centre));
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	// The light fans out from the width of the door.
	float reach = 0.235 + v * 0.27;
	float across = 1.0 - smoothstep(reach - 0.02 - v * 0.14, reach + 0.01, abs(u - 0.5));
	float along = exp(-v * 5.5) + 0.35 * exp(-v * 1.9) * (1.0 - v);
	float stood = max(foot(u, v, 0.452 + shuffle), foot(u, v, 0.548 + shuffle * 0.35));
	float grain = 0.82 + 0.18 * sin(u * 61.0 + sin(v * 9.0) * 1.5);
	ALBEDO = colour * across * along * grain * (1.0 - stood * feet * 0.96) * brightness;
}
