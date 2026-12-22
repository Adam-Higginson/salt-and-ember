// His light catching whatever hangs in the air or the water round him: a soft
// gold ball, wisps turning in it, and long shafts when he flares. A sheet that
// faces you, added over the picture.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.62, 0.28);
uniform float glow = 0.0;
// How far across the sheet the glow reaches, 0 to 1.
uniform float reach = 0.5;
uniform float shafts = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

varying flat float his_depth;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	return float((q.x ^ q.y) * 1597334673u) / 4294967295.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 middle = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	his_depth = -middle.z;
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * size, 0.0, 0.0));
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	vec2 way = at / max(far, 0.0001);
	float edge = smoothstep(1.0, 0.55, far);
	float d = far / max(reach, 0.01);
	float turn = 1.6 * far - TIME * 0.12;
	vec2 wound = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * at;
	float wisps = noise(wound * 5.0 + 20.0) * 0.6 + noise(wound * 11.0 + 40.0) * 0.4;
	float ball = exp(-d * d * 3.2) * (0.45 + 0.75 * wisps) + exp(-d * d * 60.0) * 0.6;
	float spokes = noise(way * 3.1 + 30.0 + TIME * 0.22) * noise(way * 8.0 + 60.0 - TIME * 0.3);
	spokes = smoothstep(0.20, 0.62, spokes) * pow(max(1.0 - far, 0.0), 1.4)
			* smoothstep(0.01, 0.10, far);
	vec3 warm = mix(colour, colour * vec3(1.0, 0.55, 0.5), clamp(d, 0.0, 1.0));
	// Things well in front of him stand dark against it.
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0,
			texture(depth_texture, SCREEN_UV).r, 1.0);
	float behind = -there.z / there.w - his_depth;
	edge *= smoothstep(-0.9, 0.15, behind);
	ALBEDO = (warm * ball * glow + colour * spokes * shafts) * edge;
}
