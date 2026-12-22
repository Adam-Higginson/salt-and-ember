shader_type fog;

// Wind blows the leading edge up the planks. The eye is on the shore side.
uniform float front = -12.;
// The way it blows, along the ground. [front] is measured along it.
uniform vec3 way = vec3(0., 0., 1.);

void fog() {
	vec3 p = WORLD_POSITION;
	float ahead = dot(p, way);
	float drift = TIME * 1.9;
	float curl = sin(2.3 * p.y + p.x + drift) + cos(1.8 * p.x - drift + p.z);
	float fold = sin(p.z * 3. - drift + curl);
	float mass = smoothstep(-1.6, 1.7, front - ahead + curl + fold * .42);
	float rim = 1. - smoothstep(.28, .49, length(UVW - .5));
	float weight = mass * rim;
	DENSITY = weight * (1.3 + curl * .32);
	ALBEDO = vec3(.22, .21, .34);
	EMISSION = vec3(.052, .057, .116) * weight * (1. + fold * .42);
}
