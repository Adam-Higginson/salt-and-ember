shader_type spatial;

// The shelf book comes centred in model space. Keep its painted highlights,
// page block and raised bands. Wear is strongest along the folds and corners.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 local;
varying vec3 facing;

void vertex() {
	local = VERTEX;
	facing = NORMAL;
}

float fleck(vec2 point) {
	vec3 p = fract(point.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(mix(fleck(cell), fleck(cell + vec2(1, 0)), f.x),
			mix(fleck(cell + vec2(0, 1)), fleck(cell + 1.0), f.x), f.y);
}

float star(vec2 p) {
	p = abs(p);
	return 0.042 - sqrt(p.x * p.y) * 1.7 - max(p.x * 1.2, p.y);
}

// A single boat under two stars, tooled into the front board.
float voyage(vec2 p) {
	float sail = min(min(p.x - 0.012, p.y + 0.061), 0.139 - p.x - p.y * 0.68);
	float jib = min(min(-p.x - 0.013, p.y + 0.061), 0.099 + p.x - p.y * 0.72);
	float hull = min(min(-0.081 - p.y, p.y + 0.132), 0.266 - abs(p.x) + p.y);
	float swell = min(0.154 - abs(p.x), 0.009 - abs(p.y + 0.165 + 0.009 * sin(p.x * 57.0)));
	float stars = max(star(p - vec2(-0.112, 0.157)), star((p - vec2(0.132, 0.208)) * 1.35));
	return max(max(sail, jib), max(hull, max(swell, stars)));
}

void fragment() {
	vec3 paint = texture(albedo_texture, UV).rgb * tint.rgb;
	vec3 n = normalize(facing);
	vec2 p = local.xy - vec2(0.029, 0.0);
	float fine = grain(p * 168.0);
	float stain = grain(p * 8.0) * 0.65 + grain(p * 31.0) * 0.35;
	float lightness = dot(paint, vec3(0.3, 0.6, 0.1));
	float edge = min(0.322 - abs(local.x), 0.462 - abs(p.y));
	float wear = 1.0 - smoothstep(-0.01, 0.085, edge + 0.08 * (stain - 0.5));
	float crease = 1.0 - smoothstep(0.002, 0.018, abs(local.x + 0.249));
	vec3 hide = mix(vec3(0.092, 0.021, 0.012), vec3(0.38, 0.125, 0.044), stain);
	hide = mix(hide, vec3(0.59, 0.275, 0.098), wear * (0.24 + fine * 0.6));
	hide *= (0.44 + lightness * 0.73) * (0.8 + fine * 0.32) * (1.0 - crease * 0.67);
	bool pages = (abs(n.y) > 0.56 || n.x > 0.56) && abs(local.z) < 0.083;
	bool bands = local.x < -0.27 && paint.b < 0.06 * paint.r;
	float stamp = 0.0;
	if (n.z > 0.55) {
		vec2 d = abs(p) - vec2(0.222, 0.363);
		float border = length(max(d, vec2(0))) + min(max(d.x, d.y), 0.0) - 0.028;
		float mark = max(voyage(p), 0.004 - abs(border));
		float aa = max(fwidth(mark), 0.001);
		stamp = smoothstep(-aa, aa, mark) * (0.54 + fine * 0.44);
		hide *= 0.6 + 0.4 * smoothstep(0.0, 0.012, abs(mark));
	}
	vec3 gilt = vec3(0.97, 0.596, 0.195);
	ALBEDO = pages ? paint * vec3(0.94, 0.81, 0.62) : mix(hide, gilt, bands ? 0.77 : stamp);
	ROUGHNESS = 0.76 - 0.22 * wear - stamp * 0.24;
	METALLIC = 0.23 * stamp;
}
