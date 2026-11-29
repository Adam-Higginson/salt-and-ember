// The home island's cliff pieces (the Meshy cliff kit, drawn through
// MultiMeshes by IslandPlants), in the island's one rock palette: the same
// warm neutral grey the terrain's rock texture is painted in (IslandLeaves
// sets both from its ROCK_ colours), so mesh rock and terrain rock merge.
// The light does the rest: warm on lit planes, the cool fill and ambient give
// the purple, in the shadows only.
// - The kit's texture is purple rock with grass and flowers painted on its
//   tops. Rock keeps only how light each part is, mapped onto the palette's
//   ramp; grass is drawn in the island's olive, so every piece is rock with
//   grass growing on top; the flowers are muted.
// - Near the sea the rock darkens to damp rock (by height above the water).
// - Near its own foot (the ground it stands in, from the MultiMesh's custom
//   data) a piece darkens a little and takes on the earth's colour, so it sits
//   in the ground rather than on it.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
group_uniforms palette;
uniform vec3 shade_rock : source_color = vec3(0.39, 0.37, 0.37);
uniform vec3 lit_rock : source_color = vec3(0.7, 0.65, 0.57);
// Damp rock at the waterline.
uniform vec3 damp_rock : source_color = vec3(0.24, 0.25, 0.25);
// The olive the painted grass is drawn in, from shaded to lit.
uniform vec3 grass_dark : source_color = vec3(0.36, 0.4, 0.22);
uniform vec3 grass_light : source_color = vec3(0.62, 0.61, 0.34);
// Earth at a piece's foot.
uniform vec3 earth : source_color = vec3(0.34, 0.30, 0.25);
// Grass on whatever faces up (a piece's top, a ledge): from this much facing
// up (the world normal's y) to fully grass at the second.
uniform vec2 grass_cap = vec2(0.6, 0.82);
// How much of the texture's own colour the rock keeps.
uniform float keep = 0.08;
group_uniforms placing;
// Below this many metres above the sea the rock is damp (fully so 1.2 m lower).
uniform float waterline = 1.8;
// How far up from its foot a piece is blended into the ground, in metres.
uniform float foot_blend = 0.9;
group_uniforms;

varying vec3 v_world;
varying float v_foot;
varying float v_has_foot;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The ground's height at the piece's foot, set per instance (alpha 1 when
	// it is set).
	v_foot = INSTANCE_CUSTOM.r;
	v_has_foot = INSTANCE_CUSTOM.a;
}

// A cheap value noise over the world, for ragged edges.
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec3 t = texture(albedo_texture, UV).rgb;
	float light = dot(t, vec3(0.3, 0.59, 0.11));
	// Painted grass: greener (and yellower) than it is blue.
	float grass = smoothstep(0.02, 0.09, t.g - t.b) * smoothstep(-0.06, 0.02, t.g - t.r * 0.92);
	// Painted thrift: much redder than green.
	float flower = smoothstep(0.08, 0.2, t.r - t.g) * smoothstep(0.0, 0.1, t.b - t.g);
	vec3 ramp = mix(shade_rock, lit_rock, smoothstep(0.03, 0.42, light));
	vec3 rock = mix(ramp, ramp * (t / max(light, 0.05)), keep);
	vec3 olive = mix(grass_dark, grass_light, smoothstep(0.12, 0.5, light));
	// Grass grows over the tops (#270): rock stays on the faces.
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float ragged = (noise(v_world.xz * 0.9) - 0.5) * 0.25 + (light - 0.3) * 0.2;
	float cap = smoothstep(grass_cap.x, grass_cap.y, world_normal.y + ragged);
	cap *= 1.0 - smoothstep(waterline + 0.5, waterline - 0.5, v_world.y);
	grass = max(grass, cap);
	vec3 colour = mix(rock, olive, grass);
	colour = mix(colour, vec3(0.62, 0.45, 0.47), flower * 0.6);
	float damp = smoothstep(waterline, waterline - 1.2, v_world.y);
	colour = mix(colour, damp_rock, damp * 0.85);
	float foot = smoothstep(foot_blend, 0.0, v_world.y - v_foot) * step(0.5, v_has_foot);
	colour = mix(colour, earth, foot * 0.45 * (1.0 - damp));
	ALBEDO = colour;
	ROUGHNESS = mix(0.9, 0.62, damp);
	SPECULAR = 0.1;
}
