// The same fin and wing beats as passing.gdshader and deep_paint.gdshader.
// Reef optics supply the caustics, light falloff and refraction on top.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap;
uniform bool ray = false;
uniform float phase = 0.0;
varying vec3 body;

void vertex() {
	body = VERTEX;
	if (ray) {
		float stroke = TIME * 1.64 + phase;
		float wing = abs(VERTEX.x) / 1.5;
		VERTEX.y += (sin(stroke - wing * 1.5) * pow(wing, 1.5) - sin(stroke) * 0.12) * 0.32;
		VERTEX.x += sin(stroke - VERTEX.z * 2.0) * smoothstep(0.46, 2.01, VERTEX.z) * 0.12;
	} else {
		float tail = smoothstep(-0.21, 0.52, -VERTEX.z);
		float beat = TIME * 1.35 + VERTEX.z * 5.0;
		VERTEX.x += sin(beat) * tail * tail * 0.101;
		VERTEX.z += tail * 0.014 * cos(beat * 2.0);
		VERTEX.y += sin(beat * 0.5) * 0.006 + smoothstep(0.12, 0.3, abs(VERTEX.x)) * 0.018 * sin(beat);
	}
}

void fragment() {
	if (ray) {
		// Dark indigo against the bright rippled sand, with two pale shoulder flashes.
		float flash = smoothstep(0.24, 0.47, COLOR.r);
		ALBEDO = COLOR.rgb * vec3(0.34, 0.24, 0.26) + flash * vec3(0.42, 0.31, 0.18);
	} else {
		// A few rows of ivory flecks following the taper of the back.
		vec2 p = vec2(body.x * (1.0 + 1.5 * max(-body.z, 0.0)), body.z) * vec2(29.0, 22.0);
		p.y += 0.3 * sin(p.x * 0.89);
		vec2 cell = floor(p);
		vec2 jitter = fract(sin(vec2(dot(cell, vec2(13.1, 77.9)), dot(cell, vec2(31.6, 5.7)))) * 437.43);
		float d = length(fract(p) - 0.5 + (jitter - 0.5) * 0.42);
		float edge = clamp(fwidth(d), 0.03, 0.3);
		float r = 0.1 + 0.12 * jitter.y;
		float spots = (1.0 - smoothstep(r - edge, r + edge, d)) * smoothstep(0.0, 0.07, body.y);
		ALBEDO = vec3(0.004, 0.013, 0.025) + texture(skin, UV).rgb * vec3(0.08, 0.12, 0.15)
				+ spots * vec3(0.13, 0.17, 0.18);
	}
}
