shader_type canvas_item;
// The island that drifts away in the legend (#851), its far side lost in the fog first.
uniform float lost;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	// The far side goes first.
	float far = smoothstep(1150.0, 1600.0, UV.x * 1672.0);
	c.rgb = mix(c.rgb, vec3(0.56, 0.455, 0.576), clamp(lost * (0.45 + 0.75 * far), 0.0, 0.8));
	COLOR = c;
}
