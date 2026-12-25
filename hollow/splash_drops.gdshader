// The drops a blow of the Hollow's flings out, each a stroke drawn out along the way it's going.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform float age = 9.0;
uniform float radius = 0.8;
uniform float height = 1.5;
uniform float arc = 6.2832;
uniform float stretch = 1.0;
uniform float trail = 0.0;
// How many of them this blow throws, from 0 to 1.
uniform float share = 1.0;
uniform vec3 dark : source_color = vec3(0.1, 0.13, 0.19);
uniform vec3 light : source_color = vec3(0.56, 0.68, 0.8);

varying float shade;

const float FALL = 9.0;

void vertex() {
	vec4 own = COLOR;
	float turn = (own.r - 0.5) * arc;
	float t = age - own.r * trail;
	vec3 way = vec3(sin(turn), 0.0, -cos(turn) * stretch);
	float up = sqrt(2.0 * FALL * height * mix(0.3, 1.25, own.g * own.g));
	vec3 going = way * mix(0.5, 2.6, own.b) * sqrt(height) + vec3(0.0, up, 0.0);
	vec3 at = way * radius + going * t - vec3(0.0, 0.5 * FALL * t * t, 0.0);
	vec3 now = going - vec3(0.0, FALL * t, 0.0);
	// Gone when it falls back in, before it begins, or if this blow is too light for it.
	float there = step(0.0, t) * step(0.0, at.y) * step(VERTEX.z, share);
	vec3 seen = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	vec2 along = (MODELVIEW_MATRIX * vec4(now, 0.0)).xy;
	float pace = length(along);
	along = pace > 0.01 ? along / pace : vec2(0.0, 1.0);
	float wide = mix(0.006, 0.021, own.a * own.a * own.a) * there * smoothstep(1.05, 0.55, t);
	float long_ = wide * 1.2 + 0.016 * pace * there * mix(0.6, 1.3, own.g);
	vec2 corner = UV * 2.0 - 1.0;
	seen.xy += along * corner.y * long_ + vec2(-along.y, along.x) * corner.x * wide;
	VERTEX = seen;
	NORMAL = vec3(0.0, 0.0, 1.0);
	shade = fract(own.a * 7.3);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Fat at the head, drawn to a point behind.
	float girth = mix(0.25, 1.0, smoothstep(-1.0, 0.6, p.y));
	ALPHA = smoothstep(1.0, 0.6, length(vec2(p.x / girth, p.y)));
	ALBEDO = mix(dark, light, smoothstep(0.25, 0.9, shade));
}
