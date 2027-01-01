shader_type spatial;
render_mode cull_disabled;

uniform sampler2D paint : source_color, hint_default_white;
uniform float release_amount : hint_range(0.0, 1.0);
varying vec3 point;

void vertex() {
	point = VERTEX;
}

// Distances to the two closest seeds coincide along the split in each plate.
vec2 fracture(vec3 p) {
	vec2 nearest = vec2(10.0);
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 cell = vec3(float(x), float(y), float(z));
				vec3 h = fract((floor(p) + cell) * vec3(.1031, .1030, .0973));
				h += dot(h, h.yxz + 33.33);
				vec3 offset = fract((h.xxy + h.yzz) * h.zyx);
				vec3 r = cell + offset - fract(p);
				float d = dot(r, r);
				nearest = vec2(min(nearest.x, d), min(nearest.y, max(nearest.x, d)));
			}
		}
	}
	return sqrt(nearest);
}

void fragment() {
	vec2 d = fracture(point * 3.8 + 0.045 * sin(point.zxy * 31.0));
	float seam = d.y - d.x;
	float heat = smoothstep(0.0, 0.36, release_amount);
	float edge = seam - 1.5 * smoothstep(0.32, 1.0, release_amount + point.y * 0.043);
	if (edge < 0.0) {
		discard;
	}
	ALBEDO = COLOR.rgb * texture(paint, UV).rgb;
	ROUGHNESS = .84;
	EMISSION = vec3(6.0, 2.3, .28) * heat * (1.0 - smoothstep(.0, .09 + .10 * heat, edge));
}
