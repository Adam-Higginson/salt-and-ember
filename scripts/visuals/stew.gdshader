shader_type spatial;

// One palette for the food in the bowl and on the spoon.
uniform sampler2D contacts : filter_linear;
uniform bool wood = false;
uniform bool porcelain = false;
uniform bool floating = false;
uniform bool broth = false;
uniform float fill = 1.0;
uniform float splash = -1.0;
uniform float dip = 0.0;
uniform vec2 spoon;
uniform float radius = 0.107;
varying vec2 place;
varying float local_height;

float hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx)*vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y)*h.z);
}

float paint(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i+1.0), f.x), f.y);
}

void vertex() {
	if (floating) {
		vec2 away = VERTEX.xz - spoon;
		float d = length(away);
		VERTEX.xz += away * dip * 0.7 * (1.0 - smoothstep(0.005, 0.046, d));
		VERTEX.y -= (1.0-fill)*0.007;
		VERTEX.y += 0.0007 * sin(TIME*2.5+VERTEX.x*65.0+VERTEX.z*27.0);
	}
	local_height = VERTEX.y;
	place = VERTEX.xz;
}

float band(float d, float width) {
	return 1.0 - smoothstep(width, width + max(fwidth(d), 0.42), abs(d));
}

void fragment() {
	vec2 p = place * 1000.0;
	float grain = paint(p*0.72);
	if (wood) {
		float fibre = paint(UV*vec2(24.0, 4.0));
		ALBEDO = mix(vec3(0.18, 0.046, 0.013), vec3(0.47, 0.16, 0.032), fibre);
		ROUGHNESS = 0.38;
	} else if (porcelain) {
		float a = UV.x;
		float y = UV.y + grain*0.28 + sin(a*12.0)*0.45;
		float wave = y - 58.0 - 6.0*sin(14.0*a);
		float ink = max(band(y-87.0, 5.1), band(y-77.0, 0.9));
		ink = max(ink, max(band(y-40.0, 1.15), band(y-35.0, 0.6)));
		ink = max(ink, band(wave, 1.4 + cos(a*14.0)*0.7));
		vec2 leaf = vec2(sin(14.0*a)*8.0, (y-58.0+cos(a*14.0)*8.0)*0.58);
		ink = max(ink, band(length(leaf), 1.95));
		ALBEDO = mix(vec3(0.97, 0.86, 0.68), vec3(0.025, 0.12, 0.39)*(0.6+grain), ink);
		ALBEDO *= 0.87 + 0.16*paint(p*0.13)+0.05*grain;
		ROUGHNESS = 0.24;
	} else if (broth) {
		vec2 flow = p*0.074 + vec2(0.07, -0.08)*TIME;
		float shadow = texture(contacts, place/0.256 + 0.5).r;
		float pools = paint(flow+paint(flow*2.0)*0.46);
		float oil = smoothstep(0.51, 0.68, pools);
		float edge = smoothstep(radius-0.012, radius, length(place));
		vec3 stock = mix(vec3(0.68, 0.13, 0.019), vec3(1.0, 0.49, 0.09), pools);
		stock += vec3(0.17, 0.073, 0.01)*band(pools-0.64, 0.011);
		stock *= 1.0 - 0.40*edge;
		stock *= mix(vec3(1.0), vec3(0.45, 0.19, 0.12), shadow);
		float d = length(place-spoon);
		float ripple = dip*sin(d*360.0 - TIME*11.0)*exp(-d*22.0);
		float ring = length(place-vec2(-0.018, -0.014)) - splash*0.18;
		ripple += exp(-abs(ring)*300.0) * step(0.0, splash)*(1.0-smoothstep(0.0, 0.42, splash));
		float glint = paint(vec2(p.x*0.10, p.y*0.25) + vec2(pools, ripple)+TIME*0.18);
		ALBEDO = stock*(0.86+0.12*grain+0.46*ripple);
		EMISSION = stock*0.14 + vec3(1.0, 0.79, 0.39)*smoothstep(0.83, 0.98, glint)*(1.0-shadow)*1.45;
		NORMAL = normalize(NORMAL + vec3(dFdx(pools), dFdy(pools), 0.0)*0.64);
		ROUGHNESS = 0.31-oil*0.13;
	} else {
		float streak = paint(p * vec2(1.6, 0.16));
		ALBEDO = COLOR.rgb*(0.65+grain*0.26+paint(p*0.28)*0.24+streak*0.31);
		if (floating) {
			float wet = 1.0-smoothstep(0.0, 0.004, local_height);
			ALBEDO = mix(ALBEDO, vec3(0.88, 0.28, 0.034), wet*0.46);
		}
		EMISSION = ALBEDO*0.09;
		ROUGHNESS = 0.26;
	}
}
