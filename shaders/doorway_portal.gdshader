shader_type spatial;
// Nell's front door seen from outside, as portal_door.gdshader draws it, but standing back in the
// house as far as depth goes. So somebody walking in is in front of the picture until they turn
// out of sight, and isn't cut in two by a flat pane on the sill.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);
uniform float set_back = 1.6;

void fragment() {
	ALBEDO = texture(view, (SCREEN_UV - crop.xy) / crop.zw).rgb;
	vec3 along = normalize(VERTEX);
	vec4 there = PROJECTION_MATRIX * vec4(
			VERTEX + along * set_back / max(abs(dot(along, NORMAL)), 0.3), 1.0);
	DEPTH = there.z / there.w;
}
