// Our own modelled props (tools/props), painted like the models we bought: brush
// strokes from a painted picture, laid from three sides in each part's own space
// so they never swim or smear, over the colours, worn edges and dark corners kept
// in the vertex colours. tools/props/kit.py writes each part's own space into the
// two UVs, with the grain (its longest side) up the picture.
shader_type spatial;

// The strokes, evened out so that they average mid grey (tools/props/paints.py).
uniform sampler2D strokes : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// How many times the picture repeats in a metre.
uniform float repeats = 1.2;
uniform float strength : hint_range(0.0, 1.5) = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
uniform float metal : hint_range(0.0, 1.0) = 0.0;

varying vec3 part;

void vertex() {
	part = vec3(UV, UV2.x);
}

void fragment() {
	// The way each face looks in its part's own space.
	vec3 across = dFdx(part);
	vec3 up = dFdy(part);
	vec3 facing = abs(cross(across, up));
	vec3 share = pow(facing / max(facing.x + facing.y + facing.z, 1e-12), vec3(5.0));
	share /= max(share.x + share.y + share.z, 1e-5);
	vec3 p = part * repeats;
	vec3 paint = textureGrad(strokes, p.yz, across.yz * repeats, up.yz * repeats).rgb * share.x
			+ textureGrad(strokes, p.xz, across.xz * repeats, up.xz * repeats).rgb * share.y
			+ textureGrad(strokes, p.xy, across.xy * repeats, up.xy * repeats).rgb * share.z;
	vec3 base = pow(COLOR.rgb, vec3(2.2)) * tint.rgb;
	float light = dot(paint, vec3(0.3, 0.6, 0.1)) * 2.0;
	ALBEDO = base * mix(vec3(1.0), paint * 2.0, strength);
	ROUGHNESS = clamp(roughness + (1.0 - light) * 0.12, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.3;
}
