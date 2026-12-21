shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform float phase;
uniform float radius;
uniform float turns;
uniform float width;
varying float travel;

void vertex() {
	// The mesh's Y axis runs between two joints. Rotate each cross-section around
	// that bone, then widen it in view space so a side view still catches the smoke.
	float u = UV.y;
	float t = TIME * (1.9 + 0.45 * sin(phase)) + phase;
	float a = u * TAU * turns + t + 0.42 * sin(t * 0.8 + u * 10.);
	float r = radius * (1.0 + 0.26 * sin(u * 13. - t));
	vec3 centre = vec3(r * cos(a), u - 0.5, r * sin(a));
	vec3 tangent = vec3(-r * sin(a) * TAU * turns, 1., r * cos(a) * TAU * turns);
	vec2 dir = (MODELVIEW_MATRIX * vec4(tangent, 0.)).xy;
	vec2 across = normalize(vec2(-dir.y, dir.x) + vec2(0.00001));
	vec4 pos = MODELVIEW_MATRIX * vec4(centre, 1.);
	pos.xy += length(MODEL_MATRIX[0].xyz) * across * (UV.x - 0.5) * width * (1.0 + 0.28 * cos(11. * u + t));
	POSITION = PROJECTION_MATRIX * pos;
	travel = u + phase;
}

void fragment() {
	vec2 p = vec2(UV.x * 0.135, travel * 0.48 + TIME * 0.22);
	float sweep = texture(field, p).r - 0.5;
	float ink = texture(field, p * vec2(1.7, 1.08) + sweep * 0.16).r;
	float edge = abs(UV.x - 0.5 + sweep * 0.5);
	float density = (1.0 - smoothstep(0.02, 0.46, edge)) * smoothstep(0.09, 0.64, ink);
	density *= smoothstep(0., 0.17, UV.y) * (1.0 - smoothstep(0.68, 1., UV.y));
	ALBEDO = mix(vec3(0.005, 0.01, 0.035), vec3(0.055, 0.095, 0.165), smoothstep(0.43, 0.89, ink));
	ALPHA = density * 0.79;
}
