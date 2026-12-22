// A speck of light on a small sheet: a spark, or with [ring] a bubble. It faces
// you, and adds to the picture.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float brightness = 2.2;
uniform float ring = 0.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 middle = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * size, 0.0, 0.0));
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float core = exp(-r * r * 7.0) + exp(-r * r * 40.0);
	float rim = smoothstep(0.62, 0.86, r) * smoothstep(1.0, 0.9, r)
			+ smoothstep(0.30, 0.0, distance(UV, vec2(0.34, 0.32)) * 2.0) * 0.8;
	vec3 colour = COLOR.rgb * COLOR.a;
	ALBEDO = colour * mix(core, rim, ring) * brightness * smoothstep(1.0, 0.8, r);
}
