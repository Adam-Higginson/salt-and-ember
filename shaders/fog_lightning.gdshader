// The only transparent layer in a sighting is the sky behind it.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

uniform float flash = 0.0;
uniform float strike = 0.0;
// How far above the sea the glow has its full strength, in metres.
uniform float falls_off = 17.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV - vec2(0.5, 0.52);
	float y = p.y + strike;
	float jag = 0.014*sin(42.0*y + 1.6*sin(y*78.0)) + 0.006*sin(168.0*y) + 0.002*sin(411.0*y);
	float vein = p.x + 0.17*cos(strike*3.7) - p.y * (0.17 - 0.14*strike) + jag;
	float bolt = exp(-abs(vein)*550.0) + 0.25*exp(-abs(vein)*64.0);
	float fork = vein - 0.49 * (p.y + 0.12) + 0.004*sin(y*256.0);
	bolt += exp(-abs(fork)*680.0) * smoothstep(-0.13, -0.11, p.y) * (1.0-smoothstep(-0.1, 0.04, p.y));
	float haze = exp(-dot(p, p)*7.0);
	ALBEDO = vec3(0.38, 0.62, 0.96) * haze + vec3(3.0) * bolt;
	// The sea cuts the sheet off where it goes under, so the glow has to be
	// gone by then, unevenly, as light lies in mist. The bolt still strikes down.
	float height = at.y + 1.6 * sin(at.x * 0.19 + at.z * 0.13) + 0.8 * sin(at.x * 0.47 - at.z * 0.31);
	float clear_of_sea = smoothstep(0.4, falls_off, height);
	ALPHA = flash * (1.0 - smoothstep(0.28, 0.49, length(p)))
			* mix(clear_of_sea, 1.0, min(bolt, 1.0));
}
