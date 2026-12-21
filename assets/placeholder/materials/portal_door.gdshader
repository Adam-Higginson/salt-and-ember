shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	ALBEDO = texture(view, (SCREEN_UV - crop.xy) / crop.zw).rgb;
}
