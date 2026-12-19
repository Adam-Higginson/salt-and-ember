// Limewash over uneven stone: the wall surface really bulges, not only its shading.
// For axis-aligned BoxMesh walls with subdivisions (about one every 6 cm).
// Each MeshInstance3D sets instance_shader_parameters/half_size to its box's half size, so the
// displacement fades to nothing at every face edge and neighbouring wall pieces still meet.
// Textures are projected per face in world space (one tile = tile_m metres), like triplanar.
shader_type spatial;
render_mode world_vertex_coords, cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D height_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tile_m = 2.2;
uniform float normal_strength = 1.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;
// Broad lumps of the stone under the plaster.
uniform float bulge_m = 0.035;
uniform float bulge_wavelength_m = 1.4;
// Finer relief taken from the height map (trowel ridges).
uniform float relief_m = 0.01;
uniform float edge_fade_m = 0.2;
// Darken the plaster's hollows by its own height map, as a painter would.
uniform float cavity = 0.0;

instance uniform vec3 half_size = vec3(1000.0);

varying vec3 v_world;
varying vec3 v_face;
varying vec3 v_normal;


float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}


float value_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z);
}


void face_axes(vec3 n, out vec3 t, out vec3 b) {
	vec3 a = abs(n);
	if (a.x >= a.y && a.x >= a.z) {
		t = vec3(0.0, 0.0, 1.0);
		b = vec3(0.0, 1.0, 0.0);
	} else if (a.z >= a.y) {
		t = vec3(1.0, 0.0, 0.0);
		b = vec3(0.0, 1.0, 0.0);
	} else {
		t = vec3(1.0, 0.0, 0.0);
		b = vec3(0.0, 0.0, -1.0);
	}
}


vec2 face_uv(vec3 p, vec3 t, vec3 b) {
	return vec2(dot(p, t), -dot(p, b)) / tile_m;
}


float displacement(vec3 p, vec3 t, vec3 b) {
	vec3 q = p / bulge_wavelength_m;
	float broad = value_noise(q) * 0.65 + value_noise(q * 2.3 + 7.1) * 0.35;
	float fine = textureLod(height_tex, face_uv(p, t, b), 0.0).r;
	return bulge_m * (broad * 2.0 - 1.0) + relief_m * (fine * 2.0 - 1.0);
}


void vertex() {
	vec3 n = normalize(NORMAL);
	vec3 t;
	vec3 b;
	face_axes(n, t, b);
	mat4 to_local = inverse(MODEL_MATRIX);
	vec3 local = (to_local * vec4(VERTEX, 1.0)).xyz;
	vec3 local_n = abs(normalize((to_local * vec4(n, 0.0)).xyz));
	vec3 edge = half_size - abs(local);
	float d_edge;
	if (local_n.x > 0.5) {
		d_edge = min(edge.y, edge.z);
	} else if (local_n.y > 0.5) {
		d_edge = min(edge.x, edge.z);
	} else {
		d_edge = min(edge.x, edge.y);
	}
	float fade = smoothstep(0.0, edge_fade_m, d_edge);
	float e = 0.04;
	float d0 = displacement(VERTEX, t, b);
	float dt = (displacement(VERTEX + t * e, t, b) - displacement(VERTEX - t * e, t, b)) / (2.0 * e);
	float db = (displacement(VERTEX + b * e, t, b) - displacement(VERTEX - b * e, t, b)) / (2.0 * e);
	v_face = n;
	v_normal = normalize(n - (t * dt + b * db) * fade);
	VERTEX += n * d0 * fade;
	NORMAL = v_normal;
	v_world = VERTEX;
}


void fragment() {
	vec3 t;
	vec3 b;
	face_axes(v_face, t, b);
	vec2 uv = face_uv(v_world, t, b);
	float h = texture(height_tex, uv).r;
	ALBEDO = texture(albedo_tex, uv).rgb * tint.rgb * (1.0 - cavity * (1.0 - h));
	vec3 nm = texture(normal_tex, uv).rgb * 2.0 - 1.0;
	nm.xy *= normal_strength;
	vec3 n = normalize(v_normal);
	vec3 tt = normalize(t - n * dot(n, t));
	vec3 bb = normalize(b - n * dot(n, b) - tt * dot(tt, b));
	vec3 nw = normalize(tt * nm.x + bb * nm.y + n * nm.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = roughness_value;
}
