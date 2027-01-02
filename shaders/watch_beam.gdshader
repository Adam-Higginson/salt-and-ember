// The glare of the signal lamp, seen from in front of its lens: a round bloom that always turns
// to the eye and keeps its size in the distance, so a flash reads from the jetty.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float on : hint_range(0.0, 1.0) = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.8, 0.46);
varying float seen;

void vertex() {
	// The lens looks along the lamp's own -Z.
	vec3 to_eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	float away = length(to_eye);
	seen = smoothstep(-0.05, 0.5, dot(to_eye / away, -normalize(MODEL_MATRIX[2].xyz)));
	float size = 1.0 + away * 0.075;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size,
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float core = smoothstep(0.17, 0.05, r) * 2.2;
	float halo = pow(max(1.0 - r, 0.0), 3.0) * 0.75;
	float star = pow(max(1.0 - abs(p.y) * 14.0, 0.0), 2.0) * pow(max(1.0 - abs(p.x), 0.0), 2.0) * 0.5;
	ALBEDO = warm * (core + halo + star) * on * seen;
}
