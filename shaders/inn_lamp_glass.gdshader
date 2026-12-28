// The glass chimney of the Needle & Net's oil lamps (#1154): a plain tube blown out into a
// shoulder round the flame, clear where you look through it and bright along its edges.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform float height = 0.2;
uniform vec3 warm : source_color = vec3(1.0, 0.72, 0.4);

void vertex() {
	float up = VERTEX.y / height + 0.5;
	// Narrow in the burner, widest beside the flame, then a slim neck with a small lip.
	float belly = 0.78 + 0.62 * sin(3.14159 * clamp(up * 1.7, 0.0, 1.0));
	belly = mix(belly, 0.98, smoothstep(0.42, 0.68, up)) + 0.14 * smoothstep(0.95, 1.0, up);
	VERTEX.xz *= belly;
}

void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float lip = smoothstep(0.035, 0.0, UV.y) * 0.25;
	ALBEDO = warm * (0.75 + 0.5 * edge);
	ALPHA = clamp(0.03 + 0.5 * edge + lip, 0.0, 0.6);
}
