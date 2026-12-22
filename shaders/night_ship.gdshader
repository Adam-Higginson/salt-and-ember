shader_type spatial;
// The Returners' ships out in the storm (scripts/night/night_ship.gd). The same
// hulls as the spyglass's (flagship.gdshader), with the sunset taken off them:
// all that lights them is the lantern on the bow, a flare or the lightning.
render_mode cull_disabled, fog_disabled, unshaded;

uniform vec3 pigment : source_color;
uniform bool lamp;
uniform bool linen;
uniform bool pennant;
uniform float wind_offset;
// How much of the night's murk is between you and them, and its colour.
uniform vec3 murk : source_color = vec3(0.09, 0.1, 0.2);
uniform float distance_murk = 0.42;
// How bright the lightning and the flares are now.
uniform float flash = 0.0;
uniform float flare = 0.0;
// How much of the ship the fog has taken, 0 to 1.
uniform float taken = 0.0;
uniform vec3 bank : source_color = vec3(0.4, 0.29, 0.62);
global uniform float wind_strength;
global uniform float wind_gust;
varying vec3 local;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 4375.545);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	local = VERTEX;
	float wind = min(wind_strength, 1.5) * (0.7 + 0.3 * wind_gust);
	if (pennant) {
		float phase = 12.0 * UV.x - (TIME + wind_offset) * 5.2 + UV.y * 0.45;
		VERTEX.x += 0.025 * UV.x * sin(phase) * wind;
		VERTEX.y += 0.021 * UV.x * sin(phase * 0.71) * wind;
	} else if (linen) {
		float slack = sin(UV.y * PI) * sin(PI * UV.x);
		float ripple = sin(UV.x * 27.0 + (TIME + wind_offset) * 3.4 + VERTEX.y * 7.0);
		VERTEX.z -= wind * 0.013 * slack * (ripple * 0.3 + 1.0);
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float wash = noise(local.zy * 96.0 + local.xy * 21.0);
	vec3 paint = pigment * (0.72 + 0.4 * wash);
	if (linen) {
		float seams = abs(fract(UV.x * 8.0 + 0.5) - 0.5);
		float fold = 0.8 + 0.14 * sin(UV.x * 50.27 + UV.y * 1.2);
		paint = vec3(0.8, 0.74, 0.7) * fold * (0.8 + 0.25 * wash);
		paint *= 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.045, seams));
	}
	if (pennant) {
		vec2 arch = vec2((UV.x - 0.3) * 3.25, max(0.0, 0.47 - UV.y));
		float d = abs(length(arch) - 0.29);
		float aa = max(fwidth(d), 0.002);
		paint = mix(vec3(0.03, 0.1, 0.34), vec3(1.0, 0.9, 0.74),
				1.0 - smoothstep(0.067 - aa, 0.067 + aa, d));
	}
	float sky = 0.5 + 0.5 * dot(n, up);
	vec3 light = mix(vec3(0.035, 0.045, 0.11), vec3(0.14, 0.18, 0.36), sky);
	light += vec3(1.3, 1.5, 2.1) * flash * (0.35 + 0.65 * sky);
	light += vec3(1.5, 0.22, 0.08) * flare * (0.3 + 0.7 * sky);
	vec3 c = paint * light;
	if (!pennant && !lamp) {
		// The lantern hangs under the bowsprit; the light runs back along her.
		float far = length(local - vec3(0.0, 0.185, -0.72));
		c += (paint + 0.06) * vec3(1.5, 0.66, 0.2) * (exp(-far * 5.0) * 1.7 + exp(-far * 1.7) * 0.06);
	}
	c = mix(c, murk * (1.0 + 3.0 * flash), distance_murk);
	if (lamp) {
		float pulse = 0.93 + 0.055 * sin((TIME + wind_offset) * 5.0)
				+ 0.025 * sin((TIME + wind_offset) * 13.0);
		c = vec3(2.6, 1.1, 0.25) * pulse;
	}
	// The bank's own colour closes over her, and then she comes apart in it.
	float wisp = 0.65 * noise(local.zy * 7.0 + vec2(TIME * 0.3, -TIME * 0.2))
			+ 0.35 * noise(local.zy * 23.0 - TIME * 0.4);
	float eaten = smoothstep(0.45, 1.0, taken) * 1.1;
	if (wisp < eaten) {
		discard;
	}
	float closing = smoothstep(0.0, 0.7, taken);
	closing = max(closing, step(0.001, taken) * (1.0 - smoothstep(0.0, 0.16, wisp - eaten)));
	ALBEDO = mix(c, bank, closing * (lamp ? 0.75 : 1.0));
}
