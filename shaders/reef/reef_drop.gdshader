// A drop thrown out of a splash (#1143): a bright bead that goes up, comes down and is gone
// back into the sea.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 lit : source_color = vec3(0.95, 0.97, 1.0);
// The height of the sea where the last splash was: nothing is drawn below it.
uniform float sea_at = 0.0;

varying float age;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	float size = length(MODEL_MATRIX[0].xyz) * step(sea_at - 0.02, MODEL_MATRIX[3].y)
			* (1.0 - smoothstep(0.75, 1.0, age));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(VERTEX.x, VERTEX.y * 1.35, 0.0) * size;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float round = 1.0 - smoothstep(0.65, 1.0, length(at));
	float glint = 1.0 - smoothstep(0.0, 0.4, length(at - vec2(-0.25, -0.3)));
	ALBEDO = lit * (0.88 + 0.35 * glint);
	ALPHA = round * 0.9;
}
