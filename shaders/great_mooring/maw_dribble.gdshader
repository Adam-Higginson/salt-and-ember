shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Drops spat along the way the jet is about to go: which way to run from, and no line.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 drop : source_color = vec3(0.62, 0.82, 0.9);

void fragment() {
	// UV.y runs from the mouth to the floor.
	float grain = texture(noise, vec2(UV.x * 0.6, UV.y * 1.7 - TIME * 0.9)).r;
	float small = texture(noise, vec2(UV.x * 1.3 + 0.4, UV.y * 4.3 - TIME * 1.7)).r;
	float broken = smoothstep(0.52, 0.66, grain * 0.6 + small * 0.4);
	float side = abs(dot(NORMAL, VIEW));
	float near = smoothstep(1.5, 5.0, -VERTEX.z);
	ALBEDO = drop;
	ALPHA = broken * side * side * near * 0.55 * smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.85, UV.y);
}
