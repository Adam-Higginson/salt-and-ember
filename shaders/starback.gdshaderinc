// Route centre in world XZ, followed by the clip's local +Z direction.
// Per instance so the shared water material and the horizon skirt stay untouched.
instance uniform vec4 starback_route = vec4(0.0);
instance uniform float starback_time = -1.0;

vec2 starback_local(vec2 world_xz) {
	vec2 offset = world_xz - starback_route.xy;
	vec2 forward = starback_route.zw;
	return vec2(dot(offset, vec2(-forward.y, forward.x)), dot(offset, forward));
}

float dive_ring(vec2 p, float t) {
	return length((p - vec2(0., 9.)) * vec2(.84, 1.)) - max(0., (t - 15.9) * 2.35);
}

float starback_lift(vec2 world_xz, float t) {
	vec2 p = starback_local(world_xz);
	float nose = length((p - vec2(0., -17. + t * 2.18)) * vec2(1., .65)) - 2.35;
	float bow = smoothstep(2., 4.5, t) * (1. - smoothstep(8., 10., t));
	float ring = dive_ring(p, t);
	float dive = smoothstep(15.5, 16.5, t) * (1. - smoothstep(17., 20., t));
	return .38 * exp(-nose * nose * .74) * bow + .29 * exp(-ring * ring * .6) * dive;
}

float starback_foam(vec2 world_xz, float t, float specks) {
	vec2 p = starback_local(world_xz);
	float tuft = texture(foam_noise, p * .25 + vec2(t * .09, 0.)).r;
	float arc = length((p - vec2(0., -17. + t * 2.18)) * vec2(1., .66));
	float rim = 1. - smoothstep(.15, 1.2, abs(arc - 2.1 + tuft));
	float froth = rim * smoothstep(3., 4.6, t) * (1. - smoothstep(8., 10.5, t));
	float ring_gap = abs(dive_ring(p, t) + tuft * 1.9 - .9);
	froth += smoothstep(15.6, 16.45, t) * (1. - smoothstep(16.7, 20., t))
			* (1. - smoothstep(.18, 1.9, ring_gap));
	float pool = length((p - vec2(0., clamp((t - 13.) * 3., 0., 9.))) * vec2(.64, 1.));
	froth += smoothstep(12.9, 14.8, t) * (1. - smoothstep(16.4, 18.3, t))
			* (1. - smoothstep(.4, 4., pool)) * .42;
	return min(.86, froth) * smoothstep(.33, .8, tuft * .67 + specks * .63);
}
