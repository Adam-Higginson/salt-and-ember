// Light for things with a soft surface (fur, linen, old brass, an eye), matched to
// the stylised characters: the same cap on any one light, the same cool shadow, and
// a wide gentle turn from light to shade in place of their cut edge.
// Every shader that shares a mesh with another must list these in this order.
instance uniform float light_cap : instance_index(0) = 0.85;
// x: gloss (unused here). y: how soaked, 0 to 1 and past it for running water.
// z: how sheltered from the wind. The same three the stylised shader takes.
instance uniform vec3 surface : instance_index(1) = vec3(0.0);
uniform vec4 shadow_color : source_color = vec4(0.46, 0.44, 0.58, 1.0);
uniform float ambient_strength : hint_range(0.0, 1.0) = 0.75;

vec3 capped(vec3 colour) {
	vec3 light = colour / PI;
	if (light_cap > 0.0) {
		light /= max(1.0, max(light.r, max(light.g, light.b)) / light_cap);
	}
	return light;
}

// How lit a surface is: 0 in shade, 1 in the light.
float lit_by(float facing, float shadow, bool sun) {
	return smoothstep(-0.22, 0.50, facing) * (sun ? smoothstep(0.15, 0.85, shadow) : 1.0);
}

vec3 paint_response(float facing, float lit) {
	return mix(shadow_color.rgb, vec3(0.74 + 0.28 * clamp(facing, 0.0, 1.0)), lit);
}

vec3 soaked(vec3 paint, float wet, float dark) {
	float grey = dot(paint, vec3(0.3, 0.59, 0.11));
	return mix(paint, max(mix(vec3(grey), paint, 1.28), vec3(0.0)) * (1.0 - dark), wet);
}
