shader_type canvas_item;

// Reuse the original sketch on the open journal without a second paper border.
void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	float ink = 1.0 - smoothstep(0.72, 0.97, paint.r);
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	COLOR = vec4(paint.rgb, ink * smoothstep(0.035, 0.09, edge));
}
