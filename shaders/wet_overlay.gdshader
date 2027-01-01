// Wet on anything that isn't drawn by the character shader (#1210): laid over the whole of a
// creature as another pass, it darkens what is under it, from the feet up to where the water
// came, and from the top down in the rain. Set by Soaking, which takes it off again once dry.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

// How soaked by rain (0 to 1), the water they've been in (see stylised_character's surface.w),
// and how tall they are.
uniform vec3 wet = vec3(0.0, 0.0, 1.0);
// How high their feet are above this mesh's own origin, in metres.
uniform float feet = 0.0;
uniform float darkening : hint_range(0.0, 1.0) = 0.42;

varying vec3 at;
varying float up;

void vertex() {
	at = VERTEX;
	up = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - MODEL_MATRIX[3].y - feet;
	// Clear of short fur.
	VERTEX += NORMAL * 0.0005;
}

void fragment() {
	float ragged = (sin(at.x * 61.0) + sin(at.z * 47.0 + at.x * 23.0)) * 0.02 * wet.z;
	float waded = smoothstep(0.0, 0.5, fract(wet.y) / 0.99);
	float dipped = smoothstep(-0.03, 0.02, (floor(wet.y) * 0.01 - up) / wet.z + ragged) * waded;
	float soaked = min(wet.x, 1.0);
	float rained = smoothstep(-0.15, 0.05, up / wet.z - 1.0 + soaked * 1.25 + ragged)
			* clamp(soaked * 3.0, 0.0, 1.0);
	float here = max(dipped, rained);
	ALBEDO = mix(vec3(1.0), (1.0 - darkening) * vec3(0.94, 1.0, 1.06), here);
}
