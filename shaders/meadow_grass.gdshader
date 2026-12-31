// Meadow grass built blade by blade on the GPU (#319), in the way of the
// Ghost of Tsushima grass talk: any island's grass can use it, with its own
// colours and dials. IslandGrass (scripts/terrain/island_grass.gd) is the
// first user.
//
// What the mesh carries: each instance is one small patch of ground, and its
// mesh is a set of blades whose roots are scattered across the patch. Per
// vertex, CUSTOM0 says (side across the blade -1 to 1, how far up it 0 to 1,
// the root's x and z in the patch). The shader works out everything else for
// each blade from its own random numbers and from where it stands:
// - Clumps: the ground is cut into irregular cells (Voronoi) about
//   clump_size metres across. Blades in a cell lean the same way, are about
//   the same height and shade, and are pulled a little towards its middle,
//   so the grass reads as a field of clumps, not separate plants.
// - Shape: a tapering blade that curves over along its lean, widened a
//   little when seen edge-on so it never thins to a line.
// - Wind: a noise pattern rides the shared wind (wind_travel), so gusts
//   sweep across the meadow; where one passes the blades bow and their tips
//   catch the light (sheen).
// - Walking through: blades within push_radius of push_at lean away.
// - Light: each blade's normal is turned outward across its width and
//   blended towards straight up near the root, so a clump is lit like a
//   soft mound; light() wraps the light round and lets the sun glow through
//   the tips when you look towards it.
// - Colour: dark roots, a body, and tips that drift between lush and dry in
//   broad patches, times the ground's own tint (the instance colour).
//
// Per instance (MultiMesh custom data): r its rank for thinning with
// distance (see IslandGrass), g how green its tips are (0 dry, 1 lush), b and
// a the ground's slope (rise per metre along x and z), so roots scattered
// across a patch sit on a bank instead of floating.
//
// Flowers (flower_heads on): the blades are thin stems and vertices with
// UV2.x 1 are a bloom at the stem's tip, its shape in (UV.x, UV2.y, UV.y)
// metres; blooms take the instance colour.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

// The wind is shared with everything else (the Wind autoload).
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform vec2 wind_travel;

group_uniforms shape;
// A blade's height and half-width at the root, in metres, before each
// instance's own size (its transform's y scale).
uniform float blade_height = 0.4;
uniform float blade_width = 0.012;
// How much heights vary blade to blade (0 none, 1 down to nothing).
uniform float height_jitter = 0.25;
// How far a blade's tip leans over, as a share of its height.
uniform float blade_bend = 0.35;
// How much wider a blade is drawn when seen edge-on.
uniform float edge_thicken = 1.2;
group_uniforms clumps;
uniform float clump_size = 0.7;
// 0: each blade faces its own way; 1: every blade in a clump faces its way.
uniform float clump_facing = 0.65;
// How far roots are pulled towards their clump's middle (0 to 1).
uniform float clump_pull = 0.1;
// How much clumps differ in height (a share, either way).
uniform float clump_height = 0.15;
group_uniforms wind;
// How hard the wind leans a tip, as a share of its height, at strength 1:
// always, and more under a gust.
uniform float wind_lean = 0.12;
uniform float gust_lean = 0.45;
// The gusts' size in metres and how fast they travel (metres per strength
// unit of the wind's travel).
uniform float gust_size = 9.0;
uniform float gust_speed = 3.5;
// Each blade's own quick shiver.
uniform float flutter = 0.04;
// Narrows and sinks the roots, and lightens them, so grass that stops at a path or a beach
// ends in points instead of square dark stubs (0 leaves them).
uniform float rooted = 0.0;
group_uniforms push;
// Where something pushes the grass aside (a foot's position), and how far.
uniform vec3 push_at = vec3(0.0, -10000.0, 0.0);
uniform vec3 push_tail = vec3(0.0);
uniform float push_radius = 0.8;
uniform float push_strength = 0.9;
group_uniforms colour;
uniform vec4 root_color : source_color = vec4(0.2, 0.26, 0.09, 1.0);
uniform vec4 body_color : source_color = vec4(0.42, 0.52, 0.18, 1.0);
uniform vec4 tip_lush : source_color = vec4(0.72, 0.78, 0.3, 1.0);
uniform vec4 tip_dry : source_color = vec4(0.9, 0.78, 0.38, 1.0);
// The colour tips take where a gust bows them.
uniform vec4 sheen_color : source_color = vec4(0.86, 0.85, 0.55, 1.0);
uniform float sheen = 0.45;
// How dark it is down among the roots (1: not at all).
uniform float root_shade = 0.7;
// The size of the broad lush and dry patches, in metres, and how much they
// move the tips' colour.
uniform float patch_size = 14.0;
uniform float patch_amount = 0.5;
// Whether the blades take the ground's tint (the instance colour).
uniform bool tint_from_instance = true;
group_uniforms light;
// How far light wraps round the dark side (0 none, 1 to the far side).
uniform float light_wrap = 0.75;
// How much the blade's light is the ground's (straight up) at the root and
// at the tip; the rest is the blade's own rounded normal.
uniform float ground_light_root = 0.85;
uniform float ground_light_tip = 0.35;
// How much the normal is turned outward across the blade's width.
uniform float roundness = 0.6;
// Metres from the camera over which the grass softens into masses, as a
// painter would: its light becomes the ground's and its root-to-tip
// contrast fades, so far meadow isn't a noise of single blades.
uniform float soften_from = 6.0;
uniform float soften_to = 24.0;
// Light through the blades when looking towards the light.
uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.3, 1.0);
uniform float glow = 0.8;
uniform float glow_tightness = 6.0;
group_uniforms carpet;
// Metres from the camera across the ground: full density out to fade_full,
// none from fade_gone (0 turns the fade off).
uniform float fade_full = 0.0;
uniform float fade_gone = 0.0;
// For a far layer: none nearer than fade_in_from, full from fade_in_to.
uniform float fade_in_from = 0.0;
uniform float fade_in_to = 0.0;
// How much of the density range a blade takes to grow from nothing to full.
uniform float fade_grow = 0.12;
group_uniforms flowers;
uniform bool flower_heads = false;
// A bloom's size, as a share of the mesh's.
uniform float head_scale = 1.0;
// Blooms are lifted a little so they read as spots of colour in the grass.
uniform float bloom_lift = 1.15;
// How much a bloom glows by itself, so the dusk's violet ambient doesn't
// wash its colour out, and the colour of its eye.
uniform float bloom_glow = 0.35;
uniform vec4 eye_color : source_color = vec4(0.95, 0.78, 0.3, 1.0);
group_uniforms;

varying float v_t;
varying float v_gust;
varying float v_patch;
varying float v_clump;
varying float v_head;
varying float v_green;
varying float v_glow;
varying float v_soft;
// 0 at a bloom's middle, about 1 at its rim.
varying float v_petal;


float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}


vec2 hash22(vec2 p) {
	float n = hash21(p);
	return vec2(n, hash21(p + n * 17.31 + 3.7));
}


float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}


// Two octaves, 0 to 1.
float soft_noise(vec2 p) {
	return value_noise(p) * 0.65 + value_noise(p * 2.3 + 11.7) * 0.35;
}


// The clump a point on the ground is in: xy its middle (metres), z its own
// random number.
vec3 clump_of(vec2 at) {
	vec2 q = at / clump_size;
	vec2 cell = floor(q);
	float best = 1e9;
	vec3 found = vec3(at, 0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 point = c + hash22(c);
			vec2 gap = point - q;
			float d = dot(gap, gap);
			if (d < best) {
				best = d;
				found = vec3(point * clump_size, hash21(c + 71.3));
			}
		}
	}
	return found;
}


void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	float side = CUSTOM0.x;
	float t = CUSTOM0.y;
	vec3 up = vec3(0.0, 1.0, 0.0);
	// The root, turned and spread with the instance (its x and z columns).
	vec3 spread = MODEL_MATRIX[0].xyz * CUSTOM0.z + MODEL_MATRIX[2].xyz * CUSTOM0.w;
	vec2 seed_at = origin.xz + spread.xz;
	vec2 r = hash22(seed_at * 31.7 + 0.5);
	vec2 r2 = hash22(seed_at * 17.3 + 9.1);

	vec3 clump = clump_of(seed_at);
	vec2 root_xz = mix(seed_at, clump.xy, clump_pull);
	vec2 slope = INSTANCE_CUSTOM.ba;
	vec3 root = vec3(root_xz.x, origin.y + dot(slope, root_xz - origin.xz), root_xz.y);
	// On a bank the tangent plane can leave a tuft hanging past the lip.
	// Sink the exposed end more than the blades close to the sample.
	float summit = 1.0 - smoothstep(3.5, 5.25, distance(origin.xz, vec2(14.5, 59.0)));
	float garden = 1.0 - smoothstep(3.5, 5.25, distance(origin.xz, vec2(21.0, 41.0)));
	float bank = max(summit, garden) * smoothstep(0.10, 0.70, length(slope));
	float overhang = length(root_xz - origin.xz);
	root = mix(root, origin, bank * 0.58);
	root_xz = root.xz;
	float surface_y = root.y;
	root.y -= bank * (0.06 + min(0.16, overhang * 0.4)) * (1.0 - t);

	// The further a blade stands from the spot its tuft was measured at, the deeper it goes, so
	// it still meets the ground where that dips to a path.
	root.y -= rooted * (0.05 + 0.45 * overhang) * (1.0 - t);

	// Thinning with distance: each blade has its own rank, never below its
	// patch's (the CPU draws a patch only once the carpet is that thick).
	float grow = 1.0;
	if (fade_gone > 0.0) {
		float away = length(origin.xz - CAMERA_POSITION_WORLD.xz);
		float density = 1.0 - smoothstep(fade_full, fade_gone, away);
		if (fade_in_to > 0.0) {
			density *= smoothstep(fade_in_from, fade_in_to, away);
		}
		// Scaled so every blade is full where the carpet is full.
		float rank = max(INSTANCE_CUSTOM.r, r2.x * (1.0 - fade_grow));
		grow = clamp((density - rank) / fade_grow, 0.0, 1.0);
	}

	// Shape, shared with the clump.
	float clump_tall = 1.0 + (clump.z * 2.0 - 1.0) * clump_height;
	float height = blade_height * size * clump_tall * (1.0 - height_jitter * r.x) * grow;
	height *= 1.0 - bank * (0.38 + 0.30 * r.y);
	float width = blade_width * mix(0.7, 1.25, r.y) * sqrt(size) * grow;
	float own_turn = r2.y * TAU;
	float clump_turn = clump.z * TAU * 3.0;
	vec2 facing = normalize(mix(vec2(cos(own_turn), sin(own_turn)), vec2(cos(clump_turn), sin(clump_turn)),
			clump_facing) + vec2(0.001, 0.0));
	vec3 across = vec3(-facing.y, 0.0, facing.x);
	vec2 lean = facing * blade_bend * mix(0.4, 1.25, hash21(seed_at + 5.3));

	// The wind: a steady lean, gusts riding the shared wind, a shiver.
	float gust = soft_noise((root_xz - wind_travel * gust_speed) / gust_size);
	gust = smoothstep(0.3, 0.85, gust);
	lean += wind_direction * wind_strength * (wind_lean + gust * gust_lean);
	lean += wind_direction * wind_strength * flutter
			* sin(TIME * 4.3 + r.x * TAU + dot(root_xz, wind_direction) * 1.7);
	// Pushed aside.
	vec2 off = root_xz - push_at.xz;
	// Follow the last part of the stride, letting the grass spring back behind it.
	float span2 = dot(push_tail.xz, push_tail.xz);
	float along_tail = clamp(dot(off, push_tail.xz) / max(span2, 0.0001), 0.0, 1.0);
	off -= push_tail.xz * along_tail;
	float from_push = length(off);
	float pushed = (1.0 - smoothstep(push_radius * 0.25, max(push_radius, 0.001), from_push))
			* (1.0 - smoothstep(0.18, 0.65, abs(surface_y - push_at.y - push_tail.y * along_tail)))
			* (1.0 - 0.64 * along_tail * span2);
	lean += off / max(from_push, 0.01) * pushed * push_strength;
	float leaning = length(lean);
	if (leaning > 1.3) {
		lean *= 1.3 / leaning;
		leaning = 1.3;
	}
	// A parabola over its lean, shortened so the blade keeps its length.
	float rise = height / sqrt(1.0 + leaning * leaning * 0.8);
	vec3 bow = vec3(lean.x, 0.0, lean.y) * height;
	vec3 along = up * rise * t + bow * t * t;
	vec3 tangent = normalize(up * rise + bow * 2.0 * t + vec3(0.0001));
	vec3 at_stem = root + along;

	vec3 face = normalize(cross(across, tangent));
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - at_stem);
	float edge_on = 1.0 - abs(dot(face, to_camera));
	float half_width = width * pow(1.0 - t, 0.7) * (1.0 + edge_thicken * edge_on);
	half_width *= mix(1.0, 0.18 + 0.68 * smoothstep(0.0, 0.29, t), bank);
	half_width *= mix(1.0, 0.12 + 0.88 * smoothstep(0.0, 0.42, t), rooted);
	vec3 position = at_stem + across * side * half_width;
	vec3 normal = normalize(face + across * side * roundness);

	v_head = 0.0;
	v_petal = 1.0;
	if (flower_heads && UV2.x > 0.5) {
		// A bloom at the stem's tip, turned with the stem.
		vec3 tip = root + up * rise + bow;
		vec3 shape = vec3(UV.x, UV2.y, UV.y) * head_scale * grow * mix(0.8, 1.2, r.y);
		position = tip + across * shape.x + up * shape.y + vec3(facing.x, 0.0, facing.y) * shape.z;
		// Lit like an upright face, so a low sun catches it as it does the
		// blades, rounded a little across the bloom.
		normal = normalize(face + up * 0.3 + across * shape.x * 10.0);
		v_head = 1.0;
		v_petal = clamp(length(UV) / 0.02, 0.0, 1.0);
		t = 1.0;
	}

	float soft = smoothstep(soften_from, soften_to, length(root - CAMERA_POSITION_WORLD));
	float ground = mix(mix(ground_light_root, ground_light_tip, t), 1.0, soft * 0.8);
	VERTEX = position;
	NORMAL = normalize(mix(normal, up, ground));
	v_t = t;
	v_gust = gust * wind_strength;
	v_patch = soft_noise(root_xz / patch_size + 41.0);
	v_clump = clump.z;
	v_green = INSTANCE_CUSTOM.g;
	v_soft = soft;
}


void fragment() {
	// Far off, every blade is painted nearer the field's lit middle tone.
	float t = mix(v_t, 0.75, v_soft * 0.6);
	float dry = clamp(mix(1.0 - v_green, smoothstep(0.3, 0.8, v_patch), patch_amount), 0.0, 1.0);
	vec3 tip = mix(tip_lush.rgb, tip_dry.rgb, dry);
	vec3 colour = mix(mix(root_color.rgb, body_color.rgb, rooted * 0.6), body_color.rgb,
			smoothstep(0.0, 0.45, t));
	colour = mix(colour, tip, smoothstep(0.35, 1.0, t));
	// Clumps differ a little in value, so the field has some lumps to it.
	colour *= mix(mix(0.85, 1.1, v_clump), 1.0, v_soft * 0.5);
	if (tint_from_instance) {
		colour *= mix(COLOR.rgb, vec3(1.0), t * 0.5);
	}
	colour *= mix(mix(root_shade, 1.0, rooted * 0.75), 1.0, smoothstep(0.0, 0.6, t));
	colour = mix(colour, sheen_color.rgb, clamp(v_gust, 0.0, 1.0) * t * t * sheen);
	if (v_head > 0.5) {
		colour = mix(eye_color.rgb, COLOR.rgb * bloom_lift, smoothstep(0.15, 0.45, v_petal));
		EMISSION = colour * bloom_glow;
	}
	ALBEDO = colour;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	v_glow = v_head > 0.5 ? 0.5 : t * t;
}


void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrapped = clamp((facing + light_wrap) / (1.0 + light_wrap), 0.0, 1.0);
	vec3 lit = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += lit * wrapped;
	float towards = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), glow_tightness);
	DIFFUSE_LIGHT += lit * glow_color.rgb * towards * glow * v_glow;
}
