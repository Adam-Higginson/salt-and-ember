shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// A drop of spray: a soft dab of paint drawn out along the way it flies. The particles are
// turned to their flight, so their own y is that way.

uniform vec4 colour : source_color = vec4(0.66, 0.82, 0.88, 0.36);

void vertex() {
	vec3 way = MODEL_MATRIX[1].xyz;
	float size = length(way);
	way /= max(size, 0.0001);
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(way, CAMERA_POSITION_WORLD - middle) + vec3(0.0001, 0.0, 0.0));
	vec3 at = middle + (side * VERTEX.x + way * VERTEX.y) * size;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Fat at the front, thin behind.
	p.x *= 1.0 + 0.7 * smoothstep(-0.2, 1.0, p.y);
	ALBEDO = colour.rgb;
	ALPHA = colour.a * smoothstep(1.0, 0.0, length(p)) * COLOR.a
			// One that flies at the lens would be a great white blot.
			* smoothstep(0.7, 2.4, -VERTEX.z);
}
