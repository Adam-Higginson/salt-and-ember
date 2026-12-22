// The sea closing over the lens: a ragged bright line that goes up the
// picture, blue below it. It hides the change from the world above to the deep.
shader_type canvas_item;

// Where the line is: 0 at the foot of the picture, 1 past its top.
uniform float level = 0.0;
// How much of the blue is still in front of the lens.
uniform float blue = 1.0;

void fragment() {
	float wave = sin(UV.x * 7.0 + TIME * 9.0) * 0.035 + sin(UV.x * 17.0 - TIME * 13.0) * 0.016
			+ sin(UV.x * 41.0 + TIME * 17.0) * 0.006;
	float height = 1.0 - UV.y;
	float line = level * 1.3 - 0.12 + wave;
	float under = smoothstep(line + 0.004, line - 0.004, height);
	float froth = exp(-abs(height - line) * 34.0) * smoothstep(0.0, 0.03, level) * step(level, 0.999);
	vec3 water = mix(vec3(0.02, 0.10, 0.17), vec3(0.10, 0.42, 0.50), exp(-(line - height) * 5.0));
	COLOR = vec4(mix(water, vec3(0.85, 1.0, 0.98), froth), max(under * blue, froth * 0.9));
}
