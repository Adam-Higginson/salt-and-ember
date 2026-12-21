shader_type fog;

// A second, low bank closes in at the sides of the trail. The four spans
// follow the bends, leaving the view from the chase camera clear.
uniform vec3 trail[5];
uniform vec3 eye;
uniform vec3 hero;
uniform float pressure = 0.;
uniform float strength = 1.;

float span(vec3 p, vec3 a, vec3 b) {
	vec3 d = b - a;
	float t = clamp(dot(p - a, d) / max(.001, dot(d, d)), 0., 1.);
	return length(p - a - d * t);
}

void fog() {
	vec3 p = WORLD_POSITION;
	float gap = 32.;
	for (int i = 0; i < 4; i++) {
		gap = min(gap, span(p, trail[i], trail[i+1]));
	}
	float curl = sin(p.x * .83 + TIME + sin(p.z * 1.4)) +
			cos(p.z * .62 - TIME * .69 + p.y * 1.21);
	float clear = smoothstep(.55, 2.2, span(p, eye, hero));
	float edge = smoothstep(2.5, 7., gap + curl * .74 + pressure);
	float fade = 1. - smoothstep(13., 21., length(p - hero));
	float weight = strength * fade * clear * edge;
	DENSITY = weight * (.36 + .07 * curl);
	ALBEDO = vec3(.19, .24, .42);
	EMISSION = vec3(.024, .037, .073) * weight;
}
