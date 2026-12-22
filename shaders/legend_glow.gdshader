shader_type canvas_item;
// A lamp's glow in the legend (#851): three flat rings of ink.
uniform float t;
uniform float power = 1.0;
void fragment() {
	float d = distance(UV, vec2(0.5)) * 2.0;
	d += 0.05 * sin(atan(UV.y - 0.5, UV.x - 0.5) * 11.0 + t);
	// Three flat rings of ink, not a soft bloom.
	float a = 0.34 * step(d, 0.42) + 0.26 * step(d, 0.66) + 0.18 * step(d, 0.9);
	COLOR = vec4(1.0, 0.85, 0.58, a * power);
}
