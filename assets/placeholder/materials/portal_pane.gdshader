shader_type spatial;
// A portal window's pane (PortalWindow): shows the outside camera's picture where it
// falls on the screen, so the view lines up with the room around it.
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D view : source_color, filter_linear;

void fragment() {
	ALBEDO = texture(view, SCREEN_UV).rgb;
}
