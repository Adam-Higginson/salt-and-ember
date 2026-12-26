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
// - Moss creeps over the ledges and the shoulders of the rock (faces turned
//   half up, in patches), so the top edges soften into the grass (#281).
// - Near the sea the rock darkens to damp rock (by height above the water).
// - Near its own foot (the ground it stands in, from the MultiMesh's custom
//   data) a piece darkens a little and takes on the earth's colour, so it sits
//   in the ground rather than on it.
// - Close up (#281) a detail layer fades in, laid over the world rather than
//   the model's stretched texture: fine grain, colour breakup, cracks along
//   the beds and across them, and a bump from the same noise, so the rock
//   holds up at arm's length. Past detail_far metres it costs nothing.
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
uniform vec2 grass_cap = vec2(0.5, 0.74);
// Grass draped over each piece's top edge (#281), in tongues hanging from
// the first to the second this many metres down its faces, so from the sea
// every formation reads as rock under a green cap.
uniform vec2 drape = vec2(0.5, 2.4);
// How much of the texture's own colour the rock keeps.
uniform float keep = 0.08;
group_uniforms moss;
// Moss on faces turned this far up (the world normal's y, from and to), in
// patches about moss_patch metres across, at most moss_amount of it.
uniform vec3 moss_color : source_color = vec3(0.33, 0.38, 0.2);
uniform vec2 moss_from = vec2(0.15, 0.5);
uniform float moss_patch = 3.0;
uniform float moss_amount = 0.85;
group_uniforms placing;
// Below this many metres above the sea the rock is damp (fully so 1.2 m lower).
uniform float waterline = 1.8;
// How far up from its foot a piece is blended into the ground, in metres.
uniform float foot_blend = 0.9;
group_uniforms detail;
// The close-up layer: full within detail_near metres of the camera, gone by
// detail_far.
uniform float detail_near = 4.0;
uniform float detail_far = 10.0;
// How many grains a metre, and how much they lighten and darken the rock.
uniform float grain_scale = 4.0;
uniform float grain_strength = 0.045;
// Broad patches of warmer and cooler rock, about 1 / breakup_scale metres
// across.
uniform float breakup_scale = 0.8;
uniform float breakup_strength = 0.12;
// The cracks: how many a metre, how dark, and how thin (closer to 1 is thinner).
uniform float crack_scale = 0.52;
uniform float crack_strength = 0.23;
uniform float crack_thin = 0.93;
// How strongly the grain and the cracks bump the surface.
uniform float detail_bump = 0.42;
group_uniforms;

// A hand-placed piece's foot and top (see vertex()): the ground's height at
// its foot, its top's height, 1 if the top is set, 1 if the foot is.
instance uniform vec4 piece_heights = vec4(0.0);

varying vec3 v_world;
varying float v_foot;
varying float v_has_foot;
varying float v_top;
varying float v_has_top;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The ground's height at the piece's foot, set per instance (alpha 1 when
	// it is set), and the height of its top (blue 1 when that is set).
	// In a MultiMesh (the sea stacks) they come as the instance's custom data;
	// a piece placed by hand ([IslandPiece], #317) sets piece_heights. Whichever
	// isn't used is zero.
	vec4 heights = INSTANCE_CUSTOM + piece_heights;
	v_foot = heights.r;
	v_has_foot = heights.a;
	v_top = heights.g;
	v_has_top = heights.b;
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

// A value noise through space (0 to 1), so the detail wraps round every face
// without seams or stretching.
float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
			mix(mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// A crack where the noise crosses its middle: 1 on the line, 0 away from it.
float crack(vec3 p) {
	float ridge = 1.0 - abs(noise3(p) * 2.0 - 1.0);
	return smoothstep(crack_thin, 1.0, ridge);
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
	// And hangs over the top edge in ragged tongues, longest on the gentler
	// faces.
	float tongue = mix(drape.x, drape.y, noise(v_world.xz * 0.7 + vec2(2.3, 8.1)) * 0.75
			+ noise(v_world.xz * 2.3 + v_world.y * 0.5) * 0.25);
	tongue *= 0.6 + 0.4 * smoothstep(-0.2, 0.5, world_normal.y);
	// Never more than a fifth of a piece's height, so a low rock by your feet
	// stays rock.
	tongue = min(tongue, max(v_top - v_foot, 0.0) * 0.22);
	float draped = smoothstep(v_top - tongue - 0.15, v_top - tongue + 0.15, v_world.y)
			* step(0.5, v_has_top);
	cap = max(cap, draped * smoothstep(-0.15, 0.48, world_normal.y + ragged));
	cap *= 1.0 - smoothstep(waterline + 0.5, waterline - 0.5, v_world.y);
	grass = max(grass * smoothstep(0.02, 0.48, world_normal.y + ragged), cap);
	// Moss on the shoulders of the rock, below the grass caps (#281).
	float patches = noise(v_world.xz / moss_patch + vec2(7.3, 1.9)) * 0.7
			+ noise(v_world.xy * 1.3 / moss_patch) * 0.3;
	float moss = smoothstep(moss_from.x, moss_from.y, world_normal.y + (patches - 0.5) * 0.35)
			* smoothstep(0.35, 0.6, patches) * moss_amount;
	moss *= 1.0 - smoothstep(waterline + 0.5, waterline - 0.3, v_world.y);
	// Tie each face to the bedrock while keeping its lit and shaded planes.
	float bedding = noise3(v_world * vec3(0.32, 0.68, 0.32));
	rock *= mix(vec3(0.78, 0.82, 0.94), vec3(1.06, 1.03, 0.98), smoothstep(0.28, 0.72, bedding));
	rock = mix(rock, moss_color * mix(0.8, 1.15, light), moss);

	// The close-up detail, only where it shows.
	float near = 1.0 - smoothstep(detail_near, detail_far, length(VERTEX));
	float bumps = 0.0;
	if (near > 0.001) {
		float grain = noise3(v_world * grain_scale) * 0.6 + noise3(v_world * grain_scale * 2.3) * 0.4;
		float breakup = noise3(v_world * breakup_scale + vec3(3.1, 7.7, 1.3));
		// Bedding cracks run nearly level (stretched up and down), joints cut
		// across them.
		float beds = crack(v_world * vec3(crack_scale, crack_scale * 3.2, crack_scale));
		float joints = crack(v_world * vec3(crack_scale * 1.7, crack_scale * 0.6, crack_scale * 1.7)
				+ vec3(11.0, 0.0, 5.0)) * smoothstep(0.35, 0.6, breakup);
		float cracks = max(beds, joints * 0.8) * (1.0 - grass);
		vec3 detailed = rock * (1.0 + (grain - 0.5) * 2.0 * grain_strength);
		detailed *= mix(vec3(1.0 - breakup_strength, 1.0 - breakup_strength * 0.6, 1.0),
				vec3(1.0 + breakup_strength * 0.5, 1.0 + breakup_strength * 0.3, 1.0 - breakup_strength * 0.4),
				breakup);
		detailed *= 1.0 - cracks * crack_strength;
		rock = mix(rock, detailed, near);
		bumps = (grain * 0.35 - cracks * 0.9) * near;
	}

	vec3 colour = mix(rock, olive, grass);
	colour = mix(colour, vec3(0.62, 0.45, 0.47), flower * 0.6);
	float damp = smoothstep(waterline, waterline - 1.2, v_world.y);
	colour = mix(colour, damp_rock, damp * 0.85);
	float foot = smoothstep(foot_blend, 0.0, v_world.y - v_foot) * step(0.5, v_has_foot);
	colour = mix(colour, earth, foot * 0.45 * (1.0 - damp));
	ALBEDO = colour;
	{
		// Bump mapping from the detail's height, measured across the screen
		// (Mikkelsen's surface gradient): no tangents needed. Outside the
		// branch above, so the screen derivatives are taken everywhere (far
		// off the height is 0 and the normal is left as it is).
		float h = bumps * 0.02 * detail_bump;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}
	ROUGHNESS = mix(0.9, 0.62, damp);
	SPECULAR = 0.1;
}
