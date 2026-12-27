// A bubble (#1143): a bright rim and a glint, with nothing in between. Solid, so the water's lens
// colours it with distance like everything else. It is gone where the water ends.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float top = 0.0;
varying float height;
varying float seed;

void vertex() {
	seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	float size = length(MODEL_MATRIX[0].xyz);
	// They wobble as they come up, and flatten as they grow.
	float beat = TIME * (9.0 + seed * 6.0) + seed * 40.0;
	vec2 squash = vec2(1.0 + 0.18 * sin(beat), 1.0 - 0.18 * sin(beat)) * size;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz * squash.x, 0.0),
			vec4(INV_VIEW_MATRIX[1].xyz * squash.y, 0.0), vec4(INV_VIEW_MATRIX[2].xyz, 0.0), MODEL_MATRIX[3]);
	height = MODEL_MATRIX[3].y;
	// One in your face is a ring the size of a plate: those shrink away.
	VERTEX *= smoothstep(0.7, 1.8, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float out_by = length(at);
	// Brightest where the light from above comes through: a crescent, not a ring.
	float rim = smoothstep(0.58, 0.9, out_by) * clamp(0.42 - at.y * 0.75, 0.0, 1.0);
	float glint = 1.0 - smoothstep(0.12, 0.26, distance(at, vec2(-0.32, -0.36)));
	if (out_by > 1.0 || height > top + 0.06 || rim + glint < 0.28) {
		discard;
	}
	ALBEDO = mix(vec3(0.80, 1.0, 1.0), vec3(1.0), glint) * (0.9 + 0.9 * glint);
}
