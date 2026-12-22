shader_type canvas_item;
// A boat or a figure cut out of the legend's pictures (#851), which the fog can take. Its lamp goes last.
uniform float lost;
uniform float t;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float gold = smoothstep(0.3, 0.5, c.r - c.b) * step(0.5, c.r);
	// The lamp is the last thing the fog takes.
	c.rgb = mix(c.rgb, vec3(0.565, 0.455, 0.585), clamp(lost, 0.0, 1.0) * (1.0 - gold));
	c.a *= 1.0 - smoothstep(0.8, 1.0, lost) * (1.0 - gold);
	c.rgb *= 1.0 + gold * 0.12 * sin(t * 9.0);
	COLOR = c;
}
