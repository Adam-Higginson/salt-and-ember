shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled;

uniform sampler2D distances : hint_depth_texture, filter_nearest, repeat_disable;

varying float along;
uniform float height;

void vertex() {
	along = .5 - VERTEX.y / height;
}

void fragment() {
	float depth = textureLod(distances, SCREEN_UV, 0.).r;
	vec4 hit = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2. - 1., depth, 1.);
	float gap = VERTEX.z - hit.z / max(hit.w, .00001);
	float streak = sin(UV.x * 160. + TIME * .48) * .08 + sin(UV.x * 78. - TIME * .53) * .12;
	float side = smoothstep(.22, .97, abs(dot(NORMAL, VIEW)));
	float end = smoothstep(0., .24, along) * (1. - smoothstep(.28, .98, along));
	ALBEDO = vec3(.63, 1., .9);
	ALPHA = (.68 + streak) * side * end * smoothstep(0., .85, gap) * .19;
}
