// The lit water round a lantern under the sea, seen from above it. The sea reads
// what's below it off the screen, which only has solid things on it, so this is
// laid over the top and hides itself behind the boat. INSTANCE_CUSTOM is its
// colour, and how strong it is.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler2D solid : hint_depth_texture, filter_nearest, repeat_disable;
uniform float kindled = 1.0;

varying vec3 home;
varying flat vec4 light;

void vertex() {
	home = MODEL_MATRIX[3].xyz;
	light = INSTANCE_CUSTOM;
	float size = length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(home, 1.0) + vec4(VERTEX.xy * size, 0.0, 0.0));
}

void fragment() {
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(solid, SCREEN_UV).r, 1.0);
	float nearest = -behind.z / behind.w;
	float far = -(VIEW_MATRIX * vec4(home, 1.0)).z;
	// It stirs with the surface it's seen through.
	vec2 p = UV * 2.0 - 1.0;
	p += vec2(sin(p.y * 7.0 + TIME * 1.1 + home.x), sin(p.x * 6.0 - TIME * 0.9 + home.z)) * 0.05;
	float r = length(p);
	float ball = exp(-r * r * 5.0) * 0.55 + exp(-r * r * 26.0) * 0.45;
	float breath = 0.84 + 0.16 * sin(TIME * 0.8 + home.x * 3.0 + home.z);
	ALBEDO = light.rgb * light.a * ball * breath * smoothstep(1.0, 0.75, r) * kindled
			* smoothstep(far - 0.7, far - 0.35, nearest);
}
