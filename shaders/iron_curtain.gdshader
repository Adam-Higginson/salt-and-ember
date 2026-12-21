shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

instance uniform float age = 0.0;
instance uniform float seed_angle = 0.0;
varying float profile;

void vertex() {
	float a = UV.x * 6.283185 + seed_angle;
	float rim = 0.66 + 0.19 * sin(7.0*a) + 0.11 * sin(17.0*a) + 0.04 * sin(51.0*a);
	float h = UV.y;
	float t = age * (0.78 + 0.22 * h);
	float radius = 1.7 + 4.8*t + h*h*t*(4.0+rim*4.0);
	float height = h * (rim * 33.0*t - 14.0*t*t);
	VERTEX = vec3(cos(a)*radius, height - 0.4, sin(a)*radius);
	profile = rim;
}

void fragment() {
	float streak = sin(UV.x*295.31 + 2.0*sin(UV.y*7.0 + age*3.0)) * 0.1;
	float edge = smoothstep(0.48, 0.98, UV.y + streak);
	float body = 1.0 - smoothstep(0.75, 1.0, UV.y + streak + age*0.14);
	vec3 deep = vec3(0.027, 0.094, 0.16);
	ALBEDO = mix(deep, vec3(0.51, 0.79, 0.92), clamp(edge + profile*0.25 + streak, 0.0, 1.0));
	ALPHA = body * (0.55 + streak) * (1.0 - smoothstep(0.8, 1.9, age));
}
