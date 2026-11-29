shader_type canvas_item;
// The game's name on the title: a vertical gradient from pale cream at the top
// through gold to ember at the bottom, taken from where each glyph's vertex
// sits in the label (not the glyph's own UV, which would restart on every
// letter). `band` is the top and bottom of the line of text in the label's
// own pixels; LogoLabel sets it.

uniform vec2 band = vec2(0.0, 40.0);
uniform vec4 top_color : source_color = vec4(1.0, 0.965, 0.847, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.886, 0.627, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.941, 0.659, 0.353, 1.0);

varying float line_y;

void vertex() {
	line_y = VERTEX.y;
}

void fragment() {
	float t = clamp((line_y - band.x) / max(band.y - band.x, 1.0), 0.0, 1.0);
	vec3 gradient = t < 0.5 ? mix(top_color.rgb, mid_color.rgb, t * 2.0)
			: mix(mid_color.rgb, bottom_color.rgb, (t - 0.5) * 2.0);
	COLOR = vec4(gradient, COLOR.a);
}
