// The stylised look for characters (#168): soft anime cel shading. Light and
// shadow meet at a clear edge (or a few, with bands), the shadow side is
// tinted warm rather than just darkened, highlights are small hard shapes,
// and a thin rim of light catches the lit edge. The character's own texture
// and colour are kept.
//
// Every number here is set from a CharacterStyle (scripts/art/
// character_style.gd, data/art/styles/character.tres), so all characters
// share one look and one place to tune it. docs/look.md says what each does.
shader_type spatial;
// Marks the stencil buffer wherever a stylised character is seen, so the
// painted filter can treat characters differently from the room.
stencil_mode write, compare_always, 1;
// Both sides are drawn so clothes can show their insides (see [cloth]); a
// body's back faces are thrown away, as if culled.
render_mode cull_disabled, depth_draw_opaque;

// The character's own painted texture and colour (from its imported material).
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
// Multiplies every character's colours: the shared base colour of the look.
uniform vec4 base_tint : source_color = vec4(1.0);
// The skin colour shut eyes are painted in.
uniform vec4 eyelid_color : source_color = vec4(0.9, 0.6, 0.4, 1.0);
// Shut eyes drawn closed (ClosedEyes, scripts/art/closed_eyes.gd; #172), in
// the head bone's own space: each eye's oval (middle x, y, half width and
// height; [lid_right] at -x, [lid_left] at +x), how far each is turned
// ([lid_tilt], radians), and only in front of [lid_front]. While shut, the
// oval is covered in [eyelid_color] and a lash line drawn through its
// corners, [lash_sag] of its half height lower in the middle. A zero-wide
// [lid_left] falls back to painting over whatever is eye-coloured.
uniform vec4 lid_right = vec4(0.0);
uniform vec4 lid_left = vec4(0.0);
uniform vec2 lid_tilt = vec2(0.0);
uniform float lid_front = 0.0;
uniform vec4 lash_color : source_color = vec4(0.2, 0.12, 0.07, 1.0);
uniform float lash_thickness = 0.14;
uniform float lash_sag = 0.3;

// A face that moves (FaceSpec and FaceRig, scripts/art/; #409). Off unless a
// FaceRig turns it on, and then only on the face's own triangles: the ones
// with a place on the face plate in UV2 (0,0 everywhere else, and on every
// model without a face). The plate is the face's paint seen flat from in
// front; this repaints the face from it, pushed about by the expressions,
// with the lids drawn down or up over the eyes and the irises moved to look.
// tools/anim/face/face_paint.py does the same sum to preview it: keep the two
// in step. Lengths here are in plate widths (0..1), y down.
// Paint with holes in it (a VRoid face's brows, lashes and eye highlights are
// little sheets, clear but for what's drawn on them): where the texture is
// clear nothing is drawn. Off for every other material.
uniform bool cutout = false;
// The colour is painted on the points and not in a picture (an animal's wings), so those
// colours are paint here and never the marks for hair. Set by [WildAnimal].
uniform bool point_painted = false;
uniform bool face_on = false;
uniform sampler2D face_plate : source_color, filter_linear_mipmap, repeat_disable;
// The eye whites with the irises painted out; alpha is the eye's opening.
uniform sampler2D face_eyes : source_color, filter_linear_mipmap, repeat_disable;
// The irises alone.
uniform sampler2D face_iris : source_color, filter_linear_mipmap, repeat_disable;
// Across each eye (a row each: the picture's left eye, then its right): the
// opening's top and bottom edge, and where the lash ends and starts above it.
uniform sampler2D face_edges : filter_linear, repeat_disable;
// Each eye's left and right end (xy the left eye, zw the right), its height,
// and its lid's colour.
uniform vec4 face_eye_spans = vec4(0.0);
uniform vec2 face_eye_heights = vec2(0.1);
uniform vec3 face_lid_left : source_color = vec3(0.85, 0.56, 0.34);
uniform vec3 face_lid_right : source_color = vec3(0.85, 0.56, 0.34);
// The expressions' pushes: where (xy) and how wide (zw), and how far each
// moves the paint now (its move times its expression's weight).
uniform int face_push_count = 0;
uniform vec4 face_pushes[32];
uniform vec2 face_moves[32];
// How shut the upper lids are, how far the lower lids have risen, and where
// the eyes look (-1..1: x to the picture's right, y down).
uniform float face_lid = 0.0;
uniform float face_squint = 0.0;
uniform vec2 face_gaze = vec2(0.0);
const vec2 FACE_GAZE_REACH = vec2(0.22, 0.12);
const float FACE_LID_REACH = 0.3;
const float FACE_LASH_THINS = 0.4;
const float FACE_LID_SHADE = 0.08;
const float FACE_LID_ROOF = 0.35;
const vec2 FACE_LID_STREAK = vec2(0.05, 0.12);
const float FACE_PIXEL = 1.0 / 1024.0;

// Where light turns to shadow, as the cosine between the surface and the
// light: 0 is side-on, above 0 pushes more of the body into shadow.
uniform float shadow_threshold : hint_range(-1.0, 1.0) = 0.05;
// How soft each light/shadow edge is: 0 is a hard cut.
uniform float shadow_softness : hint_range(0.0, 0.5) = 0.04;
// How much the lit side still dims as it turns from the light, 0 to 1: 0 is
// flat cel colour, higher keeps some roundness inside the light.
uniform float lit_falloff : hint_range(0.0, 1.0) = 0.35;
// How many steps from shadow to full light: 1 is two-tone.
uniform int bands : hint_range(1, 4) = 1;
// The edge between light and shadow broken into painted strokes: how far
// (0 is a clean line), how many strokes across the texture, and how much
// longer than wide each is. Laid out on the texture, so they stay put on
// the body as it moves.
uniform float brush_strength : hint_range(0.0, 1.0) = 0.0;
uniform float brush_scale = 80.0;
uniform float brush_stretch = 4.0;
// Faces take neither the strokes nor the hard edge: across a cheek the light
// grazes, they break into dark blotches that hide the face (#999). Which of
// this mesh's skin bones are the head and neck, one bit per bone (the first
// 64; set by ThirdPartyModel), and how soft the edge is there. Hair with a mesh
// or material of its own (and the twins' hair) gets no bits and keeps the
// body's strokes. A person made as one mesh can't be split that way, so their
// painted-in hair, beard and hat are softened along with the face.
uniform uvec2 face_bones = uvec2(0u);
// One of the twins' bodies, hair and scarf in one mesh.
uniform bool twin_body = false;
// How much further from the sun this character's head is put when it is drawn
// into the sun's shadows, in metres ([member CharacterParts.sun_shadow_push]):
// for a head that speckles itself in a low sun (#1038). Its shadow lands where
// it did, but no longer on anything this close behind it.
uniform float sun_shadow_push : hint_range(0.0, 0.5) = 0.0;
// A mesh following eight bones a point (the Fisherman, Ash, Orrin): Godot
// hands a shader the wrong numbers for BONE_INDICES and BONE_WEIGHTS there, so
// how much of each vertex hangs off the head comes from this picture instead,
// one texel a vertex in rows of 512 (see ThirdPartyModel.face_shares, #1033).
uniform bool finely_skinned = false;
uniform sampler2D face_shares : filter_nearest, hint_default_black;
uniform float face_softness : hint_range(0.0, 0.5) = 0.32;
// How tight a wet face's highlight is: a glow that fades out, where the rest of
// the body has a hard-edged spot. Higher is smaller (#1031).
uniform float face_shine_focus : hint_range(4.0, 64.0) = 12.0;
// The same for wet hair on the head: tighter than a face's, so it still reads
// as wet and glossy (#1033).
uniform float hair_shine_focus : hint_range(4.0, 96.0) = 32.0;
// How much wet hair's highlight takes the hair's own colour, and how strong
// it is beside [code]wet_hair_shine[/code] (#1033).
uniform float hair_shine_tint : hint_range(0.0, 1.0) = 0.8;
uniform float hair_lock_shine : hint_range(0.0, 1.5) = 0.65;
// How far out of the head, in metres, a face is lit from. Without it the head
// shadows its own skin in a fine checker where the sun grazes it, plainest on
// Low shadows (#1031). It moves more than the shadow lookup: a lamp's direction
// and distance, and so the highlight and rim, are all taken from there too.
uniform float face_shadow_lift : hint_range(0.0, 0.05) = 0.02;
// What colour the shadow side is lit with, as a share of the light: warm
// and a little purple rather than grey.
uniform vec4 shadow_color : source_color = vec4(0.46, 0.44, 0.58, 1.0);
// How much of the world's ambient light the character takes, 0 to 1.
uniform float ambient_strength : hint_range(0.0, 1.0) = 0.75;

// The highlight: how strong, how big (0 to 1) and how soft its edge is.
uniform float specular_strength : hint_range(0.0, 2.0) = 0.25;
uniform float specular_size : hint_range(0.0, 0.5) = 0.05;
uniform float specular_softness : hint_range(0.0, 0.2) = 0.02;

// The rim of light on the lit edge: strength (0 turns it off), how far in
// from the outline it reaches (0 to 1), and its colour.
uniform float rim_strength : hint_range(0.0, 2.0) = 0.3;
uniform float rim_width : hint_range(0.0, 1.0) = 0.28;
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.66, 1.0);

// Near-white cloth repainted (ClothRecolour, scripts/art/cloth_recolour.gd):
// 0 leaves the paint alone. Above [recolour_split] metres from the model's
// feet it becomes [recolour_upper], below it [recolour_lower]. Only paint
// at least [recolour_min_brightness] bright and at most
// [recolour_max_saturation] coloured counts as cloth.
uniform float recolour_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 recolour_upper : source_color = vec4(0.46, 0.6, 0.74, 1.0);
uniform vec4 recolour_lower : source_color = vec4(0.5, 0.38, 0.28, 1.0);
uniform float recolour_split = 0.93;
uniform float recolour_min_brightness : hint_range(0.0, 1.0) = 0.62;
uniform float recolour_max_saturation : hint_range(0.0, 1.0) = 0.2;

// The inside of clothes (#278): the cloth's own colour, blurred, times this,
// and always in shadow. A dark, shaded version of the outside.
uniform vec4 inside_shade : source_color = vec4(0.72, 0.66, 0.7, 1.0);

// Which of this mesh's skin bones are under clothing, one bit per bone (set
// per mesh by ThirdPartyModel from its outfit). A point mostly weighted to
// hidden bones isn't drawn, so the body never pokes through the cloth. Bit
// 30 hides loose hair, tucked in (the points CharacterModel marks with no
// red in their vertex colour).
instance uniform int hidden_bones = 0;
// 1 on clothes (set per mesh by ThirdPartyModel): their back faces, seen
// through a sleeve, a collar or a hem (their lining is dropped when they're
// fitted, tools/meshy/fit_layer.py), are drawn as the cloth's inside. 0 on
// everything else, whose back faces aren't drawn.
instance uniform float cloth = 0.0;
// PROTOTYPE: how far the surface is lit as if it were a smooth round column
// about the model's upright axis, 0 to 1. Lumps and folds in the mesh stop
// breaking the light/shadow edge into patches, leaving one clean shape.
instance uniform float round_form = 0.0;
// The column's line: a point on it and which way it runs, in the mesh's own
// space. Upright through the middle by default; a character that lies down
// or bends passes its hips and which way its body runs, or the rounding
// (made for a body standing up) shades it in dark patches.
instance uniform vec3 round_origin = vec3(0.0);
instance uniform vec3 round_axis = vec3(0.0, 1.0, 0.0);
// PROTOTYPE: the brightest any one light may be on this mesh (0 is no cap).
// A low sun hits an upright character far harder than the floor; capped, the
// lit side stays the character's own colour, warmed, and doesn't burn out.
instance uniform float light_cap = 0.0;
// How far this mesh's eyes are shut, 0 to 1 (#172). A Meshy face is one
// painted texture with no eyelids, so shut eyes are painted: whatever is
// eye-coloured (the whites, a blue iris) is painted over in [eyelid_color],
// which leaves the dark lash line the texture already has as a closed eye.
instance uniform float eyes_shut = 0.0;
// Where the head bone is now, for drawn closed eyes (set every frame): a
// point less [head_origin], measured along each head_ axis (each divided
// by its length squared), is that point in the head's own space.
instance uniform vec3 head_origin = vec3(0.0);
instance uniform vec3 head_x = vec3(1.0, 0.0, 0.0);
instance uniform vec3 head_y = vec3(0.0, 1.0, 0.0);
instance uniform vec3 head_z = vec3(0.0, 0.0, 1.0);
// PROTOTYPE: creatures with a shell (the crab). [ball_form] lights the mesh
// as a smooth dome about [ball_centre] (in the mesh's own space, [ball_radius]
// across), so a low-poly shell shades as one clean curve and not as facets.
// [shell] paints it like a shell: deeper and mottled with pale speckles on
// top, lighter and warmer underneath.
instance uniform float ball_form = 0.0;
instance uniform vec3 ball_centre = vec3(0.0);
instance uniform float ball_radius = 1.0;
instance uniform float shell = 0.0;
// x: how much of its own highlight this mesh shows (painted skin can carry
// its own highlights; the silhouette rim stays). y: how soaked the character
// is, 0 dry to 1 drenched (#747, set by Soaking), and past 1, up to 2, with the
// rain still running off them (#834): the two share one uniform
// because a shader may have no more than sixteen of them. The third is how
// far the hair is out of the wind, 1 under a roof ([HairSprings] sets it).
// The fourth is the water they've been in (#1210): how far up it came in whole
// centimetres, and after the point how wet it has left them.
instance uniform vec4 surface = vec4(1.0, 0.0, 0.0, 0.0);

// How wet things look (#747). Water darkens and deepens what it soaks
// (Lagarde, "Water drop 3b"), hair most of all, and makes it glossy: a
// smaller, brighter highlight, which shows even where the body is lit as
// a smooth round, and a brighter rim on wet hair against a lamp.
group_uniforms wet;
uniform float wet_darkening : hint_range(0.0, 1.0) = 0.38;
uniform float wet_hair_darkening : hint_range(0.0, 1.0) = 0.42;
uniform float wet_richness : hint_range(0.0, 1.0) = 0.3;
uniform float wet_shine : hint_range(0.0, 4.0) = 0.25;
uniform float wet_skin_shine : hint_range(0.0, 4.0) = 0.45;
uniform float wet_hair_shine : hint_range(0.0, 4.0) = 0.7;
uniform float wet_hair_rim : hint_range(0.0, 4.0) = 1.5;
group_uniforms;

// How high this point is above the model's feet, in metres.
varying float height;
// How far above the soaked line this point is, in metres: the rain soaks
// the head and shoulders first and creeps down (#747).
varying float soak_line;
// 1 on hair, 0 elsewhere (see vertex()).
varying float hair_here;
// How wet this point looks, 0 to 1 (worked out in fragment, used in light).
varying float wet_here;
// How much this point reads as skin (fragment, for light): only a sheen.
varying float skin_here;
// How much of this point is under clothing, 0 to 1.
varying float covered;
// x: how much of this point hangs off the head or neck (less any marked loose
// hair). y: how much is hair on the head, for a wet highlight: the loose hair,
// and on the twins every lock that hangs off the head. Both 0 to 1, in one
// varying as the shader has none to spare.
varying vec2 on_head;
#define on_face on_head.x
#define head_hair on_head.y
// The surface's real facing, in view space, kept for the rim when the
// shading uses a rounded one.
varying vec3 true_normal;
// The facing the shading uses (in view space): the surface's own, or the
// rounded one. The mesh's real NORMAL is left alone, because Godot also
// uses it to place shadows, and a rounded one there makes the mesh shadow
// itself in dark patches.
varying vec3 shade_normal;
// Where this point is in the head bone's space, for drawn closed eyes.
varying vec3 face_at;
// Where this point is on the shell, about -1 to 1 each way, and which way
// its surface faces in the mesh's own space.
varying vec3 shell_point;
varying vec3 shell_facing;
// 1 where the inside of clothes is seen (from fragment() to light()).
varying float seen_inside;
// Water standing on this point: x is a bead or a rivulet, and y, z are which
// way its surface leans (fragment, for light).
varying vec3 running;

// How much of a point hangs off hidden bones, 0 to 1.
float under_cloth(uvec4 bones, vec4 weights) {
	float share = 0.0;
	for (int i = 0; i < 4; i++) {
		if (bones[i] < 32u && ((uint(hidden_bones) >> bones[i]) & 1u) == 1u) {
			share += weights[i];
		}
	}
	return share;
}


// How much of a point hangs off the head and neck, 0 to 1.
float of_head(uvec4 bones, vec4 weights) {
	float share = 0.0;
	for (int i = 0; i < 4; i++) {
		uint bone = bones[i];
		// The mask ends at 64. Past it a twin's body has only its hair chains
		// (HairRig), which hang off the head.
		if (bone < 64u ? ((face_bones[bone / 32u] >> (bone % 32u)) & 1u) == 1u : twin_body) {
			share += weights[i];
		}
	}
	return share;
}


// One drawn closed eye at [param at] (head space): how far it's covered
// (x) and how far it's on the lash line (y).
vec2 closed_eye(vec3 at, vec4 eye, float tilt) {
	vec2 from = at.xy - eye.xy;
	// Along and across the eye, as it's turned.
	vec2 d = vec2(cos(tilt) * from.x + sin(tilt) * from.y, -sin(tilt) * from.x + cos(tilt) * from.y);
	vec2 n = d / max(eye.zw, vec2(0.0001));
	float cover = 1.0 - smoothstep(0.9, 1.15, length(n));
	float line_y = -lash_sag * eye.w * (1.0 - n.x * n.x);
	float lash = (1.0 - smoothstep(lash_thickness * 0.5, lash_thickness, abs(d.y - line_y)))
			* (1.0 - smoothstep(0.8, 1.0, abs(n.x)));
	return vec2(cover, lash);
}


// Only the approved twin surfaces carry these rest-pose colour channels
// (twin_body, declared above).
uniform bool twin_cheeks = false;
// Only Fern's personal material enables this, with zero for closed lips.
uniform float fern_opening = -1.0;

// Optional on painted faces only. The rigged twins have their own moving eyes.
uniform vec4 eye_centres;
uniform vec4 eye_shape;
uniform vec4 iris_colour : source_color;
uniform vec3 eye_motion;
varying vec4 cornea;
uniform vec4 scarf_dye : source_color = vec4(0.0);
// A twin's scarf is painted and modelled into the one mesh. Taken off, what is
// crimson under it is drawn in close and painted as the nightshirt's collar.
uniform float scarf_off = 0.0;
uniform vec4 collar_colour : source_color = vec4(0.74, 0.57, 0.47, 1.0);
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;


// How much of a twin's paint is the scarf's crimson, 0 to 1.
float scarf_cloth(vec3 colour) {
	float red = (colour.r - max(colour.b, colour.g)) / max(0.001, colour.r);
	return smoothstep(0.64, 0.805, red);
}


void vertex() {
	if (twin_body && COLOR.g > 0.0) {
		float phase = TIME * 3.4 + MODEL_MATRIX[3].x * 0.2 + VERTEX.x * 13.0;
		float flex = (0.004 + wind_gust * 0.004) * COLOR.g * clamp(wind_strength, 0.0, 1.4)
				* (1.0 - surface.z);
		vec3 breeze = vec3(wind_direction.x, 0.0, wind_direction.y);
		breeze *= 0.58 + 0.5 * sin(phase) + 0.21 * sin(phase * 2.17);
		breeze.y = 0.23 * sin(phase + 0.8);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * breeze * flex;
	}
	if (twin_body && scarf_off > 0.0 && COLOR.b > 0.0) {
		float worn = scarf_cloth(textureLod(albedo_texture, UV, 2.0).rgb) * COLOR.b;
		VERTEX -= NORMAL * 0.02 * worn * scarf_off;
	}
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - MODEL_MATRIX[3].y;
	// Soaked through by 0.8: the line runs from over the head to the feet.
	soak_line = height - 1.35 * (1.0 - min(surface.y, 1.0) * 1.25);
	// The twins mark their hair by how it flexes (green); everyone else's
	// loose hair has no red.
	hair_here = twin_body ? smoothstep(0.05, 0.3, COLOR.g) : (COLOR.r < 0.5 && !point_painted ? 1.0 : 0.0);
	// Nothing is hidden by bone on a finely skinned body: its covered triangles
	// are cut from the mesh instead (ThirdPartyModel.without_covered).
	covered = hidden_bones == 0 || finely_skinned ? 0.0
			: under_cloth(BONE_INDICES, BONE_WEIGHTS);
	on_face = 0.0;
	head_hair = hair_here;
	if (face_bones != uvec2(0u)) {
		float head = finely_skinned
				? texelFetch(face_shares, ivec2(VERTEX_ID % 512, VERTEX_ID / 512), 0).r
				: of_head(BONE_INDICES, BONE_WEIGHTS);
		head = smoothstep(0.2, 0.8, head);
		// The twins' face and neck are meshes of their own, so what hangs off
		// the head on their body is hair.
		if (twin_body) {
			head_hair = max(hair_here, head * (1.0 - COLOR.b));
		} else {
			on_face = head * (1.0 - hair_here);
		}
	}
	if (((uint(hidden_bones) >> 30u) & 1u) == 1u && COLOR.r < 0.5) {
		covered = 1.0;
	}
	true_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	face_at = vec3(0.0);
	if (eyes_shut > 0.0 && lid_left.z > 0.0) {
		vec3 from_head = VERTEX - head_origin;
		face_at = vec3(dot(from_head, head_x), dot(from_head, head_y), dot(from_head, head_z));
	}
	shell_point = (VERTEX - ball_centre) / max(ball_radius, 0.0001);
	shell_facing = NORMAL;
	vec3 shaded = NORMAL;
	if (ball_form > 0.0) {
		// A dome: squashed a little, so the top faces up more than a ball's.
		vec3 dome = normalize(shell_point * vec3(1.0, 1.6, 1.0) + vec3(0.0, 0.25, 0.0));
		shaded = normalize(mix(shaded, dome, ball_form));
	}
	if (round_form > 0.0) {
		vec3 from_line = VERTEX - round_origin;
		from_line -= round_axis * dot(from_line, round_axis);
		vec3 outward = normalize(from_line + vec3(0.0, 0.0, 0.0001));
		shaded = normalize(mix(shaded, outward, round_form));
	}
	shade_normal = MODELVIEW_NORMAL_MATRIX * shaded;
	// The sun's shadow camera looks on without perspective and takes in metres;
	// a lamp's doesn't, and lamps are left as they are.
	if (IN_SHADOW_PASS && sun_shadow_push > 0.0 && PROJECTION_MATRIX[3][3] == 1.0
			&& PROJECTION_MATRIX[0][0] < 0.9) {
		VERTEX += inverse(mat3(MODEL_MATRIX)) * -INV_VIEW_MATRIX[2].xyz
				* sun_shadow_push * min(on_face * 4.0, 1.0);
	}
}


// A random number from 0 to 1 for each whole-numbered spot.
float brush_hash(vec2 spot) {
	return fract(sin(dot(spot, vec2(127.1, 311.7))) * 43758.5453);
}


// Smooth noise: the random numbers blended between spots.
float brush_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(brush_hash(cell), brush_hash(cell + vec2(1.0, 0.0)), f.x),
			mix(brush_hash(cell + vec2(0.0, 1.0)), brush_hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}


// Model-space freckles. Fade fine marks before they become subpixel noise.
vec3 sun_kissed(vec3 paint, vec3 cheek) {
	vec2 p = (cheek.xy - 0.5) * vec2(250.0, 200.0);
	vec2 spot = vec2(abs(p.x) - 41.0, p.y + 7.0) / vec2(27.0, 19.0);
	float blush = exp(-dot(spot, spot)) * cheek.z;
	float wash = brush_noise(p * vec2(0.08, 0.16)) - 0.5;
	paint *= 1.0 + blush * vec3(0.04, -0.17, -0.09) + wash * cheek.z * 0.065;
	vec2 field = p / 9.0;
	vec2 cell = floor(field);
	float seed = brush_hash(cell);
	vec2 centre = 0.24 + 0.52 * vec2(seed, brush_hash(cell + 31.0));
	float width = max(0.04, 0.5 * length(fwidth(field)));
	float radius = mix(0.105, 0.21, seed);
	float dot_mask = 1.0 - smoothstep(radius - width, radius + width, distance(fract(field), centre));
	float band = (1.0 - smoothstep(5.0, 15.0, abs(p.y))) * (1.0 - smoothstep(44.0, 63.0, abs(p.x)));
	float freckles = dot_mask * band * cheek.z * smoothstep(0.28, 0.55, seed);
	return paint * (1.0 - vec3(0.30, 0.45, 0.48) * freckles * (1.0 - smoothstep(0.19, 0.52, width)));
}


// The second UV holds rest coordinates. Fern's grin sits 1.214 m above her feet.
vec3 fern_lips(vec3 paint, vec2 point) {
	float x = abs(point.x);
	float patch = (1.0 - smoothstep(0.036, 0.045, x))
			* smoothstep(-0.036, -0.026, point.y) * (1.0 - smoothstep(0.009, 0.015, point.y));
	vec3 skin = vec3(0.65, 0.23, 0.099) * (1.0 - x * 4.0);
	float u = x / 1.12;
	float line = point.y + 0.005 - 5.4 * u * u;
	float taper = 1.0 - pow(min(1.0, u / 0.022), 2.0);
	float opening = fern_opening * taper * 0.005;
	float dist = abs(line + opening * 0.7);
	float lip = (1.0 - smoothstep(0.0005 * taper, 0.002 + opening, dist))
			* (1.0 - smoothstep(0.016, 0.023, u));
	skin = mix(skin, vec3(0.53, 0.112, 0.065), 0.52 * taper * (1.0 - smoothstep(0.003, 0.007, dist)));
	return mix(paint, mix(skin, vec3(0.095, 0.018, 0.012), lip), patch);
}


// Work in iris radii so the same brushwork fits both wide and narrow eyes.
// The aperture rides the blink shape. Fade out the glints as the lids meet.
vec3 painted_eyes(vec3 paint, vec2 point, vec3 facing, out vec3 gleam, out vec4 dome) {
	gleam = vec3(0.0);
	dome = vec4(0.0);
	bool left = point.x < (eye_centres.x + eye_centres.z) * 0.5;
	vec2 local = point - (left ? eye_centres.xy : eye_centres.zw);
	float across = local.x / eye_shape.x;
	float up = (local.y - eye_shape.z * local.x * (left ? -1.0 : 1.0)) / eye_shape.y;
	float upper = 1.1 - 0.9 * across * across - up;
	float lower = 0.9 - 0.64 * across * across + up;
	float edge = min(min(upper, lower), (1.0 - abs(across)) * 2.5);
	float footprint = fwidth(point.x) / eye_shape.w;
	float aa = clamp(footprint, 0.045, 0.24);
	float mask = smoothstep(-0.32, 0.17, edge) * (1.0 - smoothstep(0.46, 0.93, eye_motion.z));
	// Blend back to the mipmapped painting below a couple of pixels.
	mask *= 1.0 - smoothstep(0.65, 1.3, footprint);
	if (mask <= 0.0) {
		return paint;
	}

	vec2 centre = local / eye_shape.w - vec2(0.0, 0.12);
	vec2 iris = centre - eye_motion.xy * vec2(0.36, 0.21);
	float radius = length(iris);
	float ring = max(0.0, 1.0 - abs(radius - 0.735) * 3.8);
	float fibre = 0.9 + 0.1 * cos(atan(iris.y, iris.x + 0.00001) * 21.0 + 5.0 * radius);
	float glow = (1.0 - 0.67 * smoothstep(-0.78, 0.32, iris.y)) * pow(ring, 0.75) * fibre;
	vec3 ink = iris_colour.rgb * (0.12 + glow) + vec3(0.004, 0.003, 0.003);
	ink = mix(vec3(0.009, 0.0035, 0.005), ink, smoothstep(0.54 - aa, 0.54 + aa, radius));
	vec3 white = vec3(0.68, 0.57, 0.47) * (0.83 - 0.37 * across * across);
	vec3 eye = mix(ink, white, smoothstep(1.0 - aa, 1.0 + aa, radius));
	eye *= mix(0.43, 1.0, smoothstep(0.0, 0.93, upper));

	// A painted window reflection plus a smaller response to actual lights.
	vec2 spot = centre - vec2(-0.29, 0.25) + facing.xy * 0.14;
	float spark = 1.0 - smoothstep(0.174 - aa, 0.174 + aa, length(spot * vec2(0.9, 1.07)));
	float fleck = 1.0 - smoothstep(0.034, 0.11, length(centre - vec2(0.29, -0.30)));
	float sheen = 1.15 * spark + 0.395 * fleck + 0.1 * exp(-dot(spot, spot) * 5.8);
	gleam = mask * (vec3(1.0, 0.84, 0.65) * sheen + eye * 0.18);
	dome = vec4(normalize(vec3(centre * vec2(0.49, 0.63) + facing.xy * 0.3, 1.0)), mask);
	return mix(paint, eye, mask);
}


// Rest-space slopes in RG, painted line strength in B. The mesh uses A for depth.
uniform sampler2D face_relief : filter_linear_mipmap, repeat_disable;
uniform bool has_face_relief = false;
varying vec3 skin_normal;
// Skin lit by the face's real shape with a wide painted edge, not the rounded form the
// rest of the cast uses (#1185). Only a style that asks for it sets this.
uniform bool gentle_skin = false;
varying vec2 skin_finish;


float skin_oval(vec2 uv, vec2 centre, vec2 radius) {
	vec2 q = (uv - centre) / radius;
	return exp(-dot(q, q));
}


// Beads and rivulets on a wet surface, as a height from 0 to 1. [param at] is
// in metres: across the body, and up it. Small beads stand still. Others
// gather, let go, and run down with a trail behind them.
float water_on(vec2 at) {
	vec2 grid = at * 105.0;
	vec2 cell = floor(grid);
	vec2 from = fract(grid) - 0.5;
	float r = brush_hash(cell);
	from += (vec2(r, brush_hash(cell + 9.7)) - 0.5) * 0.55;
	float swell = 0.55 + 0.45 * sin(TIME * (0.25 + r * 0.5) + r * 40.0);
	float size = (0.12 + 0.2 * r) * swell;
	float water = smoothstep(size, size * 0.35, length(from)) * step(0.62, r);
	for (int i = 0; i < 2; i++) {
		float lanes = i == 0 ? 30.0 : 53.0;
		float x = at.x * lanes + float(i) * 3.3;
		float lane = floor(x);
		float q = brush_hash(vec2(lane, 3.0 + float(i)));
		float across = fract(x) - 0.5 + 0.2 * sin(at.y * 33.0 + q * 50.0);
		// It sticks, then runs.
		float t = TIME * (0.12 + 0.2 * q) + q * 13.0;
		float down = fract(t + 0.09 * sin(t * 19.0));
		float gap = at.y - (1.75 - down * 1.95);
		float head = smoothstep(0.24, 0.05, length(vec2(across, gap * lanes * 0.42)));
		float trail = smoothstep(0.15, 0.03, abs(across)) * step(0.0, gap)
				* (1.0 - smoothstep(0.0, 0.3, gap)) * 0.8;
		water = max(water, max(head, trail) * step(0.4, q));
	}
	return water;
}


void fragment() {
	if (covered > 0.5 || (!FRONT_FACING && cloth < 0.5)) {
		discard;
	}
	seen_inside = FRONT_FACING ? 0.0 : 1.0;
	wet_here = 0.0;
	skin_here = 0.0;
	running = vec3(0.0);
	vec4 painted = texture(albedo_texture, UV) * albedo_color;
	if (point_painted) {
		painted.rgb *= COLOR.rgb;
	}
	if (cutout && painted.a < 0.5) {
		discard;
	}
	if (seen_inside > 0.5) {
		// The cloth's colour hereabouts, not its fine paint: an inside is
		// seen in shadow, where detail doesn't show.
		painted = textureLod(albedo_texture, UV, 4.0) * albedo_color * inside_shade;
	}
	vec3 paint = painted.rgb;
	if (fern_opening >= 0.0) {
		paint = fern_lips(paint, UV2 - vec2(0.0, 1.214));
	}
	if (face_on && seen_inside < 0.5 && (UV2.x > 0.001 || UV2.y > 0.001)) {
		vec2 at = UV2;
		vec2 push = vec2(0.0);
		for (int i = 0; i < face_push_count; i++) {
			vec2 from = (at - face_pushes[i].xy) / face_pushes[i].zw;
			push += face_moves[i] * exp(-dot(from, from));
		}
		// Where on the plate this point's paint comes from.
		vec2 q = at - push;
		vec2 across = dFdx(at);
		vec2 down_ = dFdy(at);
		// How much of this point is repainted: nothing where nothing moved.
		float changed = clamp(length(push) / (2.5 * FACE_PIXEL), 0.0, 1.0);
		vec3 face = textureGrad(face_plate, q, across, down_).rgb;
		float looking = smoothstep(0.0, 0.08, length(face_gaze));
		for (int eye = 0; eye < 2; eye++) {
			vec2 span = eye == 0 ? face_eye_spans.xy : face_eye_spans.zw;
			float eye_height = eye == 0 ? face_eye_heights.x : face_eye_heights.y;
			vec3 lid_colour = eye == 0 ? face_lid_left : face_lid_right;
			float along = (q.x - span.x) / max(span.y - span.x, 0.0001);
			// The lids reach a little past the eye's corners, easing off.
			float past = max(max(-along, along - 1.0), 0.0) / FACE_LID_REACH;
			if (past >= 1.0) {
				continue;
			}
			float ease = (1.0 - past) * (1.0 - past);
			vec4 edges = texture(face_edges, vec2((clamp(along, 0.0, 1.0) * 63.0 + 0.5) / 64.0,
					(float(eye) + 0.5) / 2.0));
			float top = edges.r;
			float bottom = edges.g;
			float low = edges.b;
			float high = edges.a;
			if (past <= 0.0) {
				// The open eye: the white, and the iris where it's looking.
				vec4 white = textureGrad(face_eyes, q, across, down_);
				vec4 iris = textureGrad(face_iris, q - face_gaze * eye_height * FACE_GAZE_REACH,
						across, down_);
				face = mix(face, mix(white.rgb, iris.rgb, iris.a), white.a);
				changed = max(changed, white.a * looking);
			}
			// The upper lid: the lash carried down (thinner as it shuts), and
			// the skin above it stretched down after it, as a lid is. Nothing
			// is painted in: it is all the face's own paint, moved.
			float drop = face_lid * (bottom - low + 1.5 * FACE_PIXEL) * ease;
			float lash = max(low - high, 0.0);
			float shut = clamp(drop / eye_height, 0.0, 1.0);
			float thick = lash * (1.0 - FACE_LASH_THINS * shut);
			float roof = high - FACE_LID_ROOF * eye_height;
			float edge = low + drop;
			float rise = face_squint * (bottom - top) * 0.45 * ease;
			float cheek = eye_height * 0.5;
			float foot = bottom + cheek;
			if (drop > 0.01 * FACE_PIXEL && q.y > roof && q.y <= edge) {
				if (q.y > edge - thick) {
					face = textureGrad(face_plate,
							vec2(q.x, low - (edge - q.y) * lash / max(thick, 0.00001)),
							across, down_).rgb;
				} else {
					face = textureGrad(face_plate, vec2(q.x, roof + (q.y - roof) * (high - roof)
							/ max(edge - thick - roof, 0.00001)), across, down_).rgb;
					// Dark paint caught in the stretch (the lash's tails, a
					// crease) would smear into streaks: the lid's own colour
					// there instead. Judged as it looks, not in linear light.
					vec3 seen_lid = pow(lid_colour, vec3(1.0 / 2.2));
					vec3 seen_face = pow(face, vec3(1.0 / 2.2));
					float streak = clamp((max(seen_lid.r, max(seen_lid.g, seen_lid.b))
							- max(seen_face.r, max(seen_face.g, seen_face.b)) - FACE_LID_STREAK.x)
							/ FACE_LID_STREAK.y, 0.0, 1.0);
					face = mix(face, lid_colour, streak);
					face *= 1.0 - FACE_LID_SHADE * shut
							* clamp((q.y - roof) / max(edge - roof, 0.00001), 0.0, 1.0);
				}
				changed = 1.0;
			} else if (rise > 0.01 * FACE_PIXEL && q.y < foot && q.y >= bottom - rise) {
				// The lower lid: the skin under the eye pushed up over its foot.
				face = textureGrad(face_plate,
						vec2(q.x, foot - (foot - q.y) * cheek / (cheek + rise)), across, down_).rgb;
				changed = 1.0;
			}
		}
		paint = mix(paint, face, changed);
	}
	if (recolour_strength > 0.0) {
		// Judge the paint as it looks (sRGB), not in the linear light the
		// texture arrives in, where pale cream reads dark and coloured.
		vec3 seen = pow(paint, vec3(1.0 / 2.2));
		float brightest = max(seen.r, max(seen.g, seen.b));
		float darkest = min(seen.r, min(seen.g, seen.b));
		float saturation = (brightest - darkest) / max(brightest, 0.001);
		float cloth_share = smoothstep(recolour_min_brightness - 0.08, recolour_min_brightness, brightest)
				* (1.0 - smoothstep(recolour_max_saturation, recolour_max_saturation + 0.06, saturation));
		vec3 dye = height > recolour_split ? recolour_upper.rgb : recolour_lower.rgb;
		// Keep the cloth's own folds and shading: dye it, scaled by its brightness.
		vec3 dyed = dye * clamp(brightest / 0.85, 0.0, 1.2);
		paint = mix(paint, dyed, cloth_share * recolour_strength);
	}
	if (eyes_shut > 0.0 && lid_left.z > 0.0) {
		// Drawn closed: lids over both eyes, and a lash line across each.
		float in_front = smoothstep(lid_front - 0.3, lid_front + 0.3, face_at.z);
		vec2 eye = max(closed_eye(face_at, lid_right, lid_tilt.x),
				closed_eye(face_at, lid_left, lid_tilt.y)) * in_front * eyes_shut;
		paint = mix(paint, eyelid_color.rgb, eye.x);
		paint = mix(paint, lash_color.rgb, eye.y);
	} else if (eyes_shut > 0.0) {
		// Judged as it looks (sRGB): near white, or bluer than it is red or green.
		vec3 looks = pow(clamp(paint, 0.0, 1.0), vec3(1.0 / 2.2));
		float white = smoothstep(0.6, 0.75, min(looks.r, min(looks.g, looks.b)));
		float blue = smoothstep(0.0, 0.05, looks.b - max(looks.r, looks.g));
		paint = mix(paint, eyelid_color.rgb, clamp(white + blue, 0.0, 1.0) * eyes_shut);
	}
	if (shell > 0.0) {
		float top = smoothstep(-0.25, 0.6, normalize(shell_facing).y);
		vec3 at = shell_point * 4.2;
		// Soft blotches, and small pale speckles among them.
		float blotch = sin(at.x * 1.7 + sin(at.z * 2.3)) * sin(at.z * 1.9 + sin(at.x * 1.3));
		float speckle = sin(at.x * 5.3 + sin(at.z * 4.1) * 2.0) * sin(at.z * 6.1 + sin(at.x * 3.7) * 2.0);
		vec3 under = paint * vec3(1.3, 1.08, 0.92);
		vec3 over = paint * vec3(0.82, 0.52, 0.5);
		over = mix(over, paint * vec3(0.62, 0.36, 0.4), smoothstep(0.1, 0.7, blotch) * 0.7);
		over = mix(over, paint * vec3(1.45, 1.05, 0.85), smoothstep(0.72, 0.9, speckle) * 0.8);
		paint = mix(paint, mix(under, over, top), shell);
	}
	if (twin_body && scarf_off > 0.0) {
		float bare = scarf_cloth(paint) * step(0.01, COLOR.b) * scarf_off;
		paint = mix(paint, collar_colour.rgb * clamp(0.55 + paint.r * 1.6, 0.0, 1.0), bare);
	} else if (twin_body && scarf_dye.a > 0.0) {
		// Dye only the original crimson, retaining its painted folds.
		float dye = scarf_cloth(paint) * COLOR.b * scarf_dye.a;
		paint = mix(paint, scarf_dye.rgb * paint.r * 4.3, dye);
	}
	if (twin_cheeks) {
		paint = sun_kissed(paint, COLOR.gba);
	}
	cornea = vec4(0.0);
	if (eye_shape.x > 0.0 && eye_shape.y > 0.0 && eye_shape.w > 0.0) {
		vec3 gleam;
		paint = painted_eyes(paint, UV2 * 1000.0, true_normal, gleam, cornea);
		EMISSION = gleam;
	}
	skin_finish = vec2(0.0);
	skin_normal = true_normal;
	if (has_face_relief) {
		// Match CharacterModel._sculpt_face. Follow the moving surface even
		// across texture seams and when the cheeks lift in a smile.
		vec2 mm = UV2 * 1000.0 - vec2(0.0, 1395.0);
		vec2 coord = mm / 192.0 + 0.5;
		vec3 slope = texture(face_relief, coord).rgb;
		vec2 sx = dFdx(coord), sy = dFdy(coord);
		vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
		float orientation = sign(sx.x * sy.y - sx.y * sy.x);
		vec3 tx = normalize((px * sy.y - py * sx.y) * orientation + vec3(1e-9));
		vec3 ty = normalize((py * sx.x - px * sy.x) * orientation + vec3(1e-9));
		skin_normal = normalize(normalize(true_normal) + tx * slope.x + ty * slope.y);

		vec2 at = vec2(abs(mm.x - 1.0), mm.y);
		float area = smoothstep(-110.0, -92.0, at.y) * (1.0 - smoothstep(58.0, 83.0, at.y))
				* (1.0 - smoothstep(79.0, 96.0, at.x));
		float cheek = skin_oval(at, vec2(45.0, -24.0), vec2(22.0, 18.0));
		float nose = skin_oval(at, vec2(0.0, -22.0), vec2(19.0, 14.0));
		float eyes = skin_oval(at, vec2(33.0, 0.0), vec2(19.0, 8.0));
		float lips = skin_oval(at, vec2(0.0, -49.0), vec2(29.0, 7.0));
		float hue = smoothstep(0.035, 0.15, paint.r - paint.b)
				* smoothstep(0.10, 0.22, paint.g / max(0.001, paint.r));
		float skin = area * hue * (1.0 - smoothstep(0.32, 0.68, eyes)) * (1.0 - cornea.w)
				* (1.0 - smoothstep(0.45, 0.92, lips));
		skin_finish = vec2(skin, 0.022 + 0.047 * cheek + 0.071 * nose);

		// Soften similar colours and lift the ink where light describes the fold.
		vec3 broad = textureLod(albedo_texture, UV, 2.3).rgb * albedo_color.rgb;
		float balance = 1.0 - smoothstep(0.04, 0.35, length(broad - paint));
		vec3 softer = mix(paint, broad, 0.23 * balance);
		softer *= vec3(1.02, 1.045, 1.06) + vec3(-0.04, 0.02, 0.015) * cheek;
		paint = mix(paint, softer, skin);
		paint += max(vec3(0.32, 0.097, 0.036) - paint, vec3(0.0))
				* clamp(slope.b * 1.8, 0.0, 0.63) * skin;
	}
	if (gentle_skin) {
		// Less of the one orange: a little blue back into the skin.
		paint.b += 0.12 * max(paint.g - paint.b, 0.0);
		paint *= 0.90;
	}
	if (surface.y > 0.0 || surface.w > 0.0) {
		// A ragged line, not a ruled one.
		float line = soak_line + (brush_noise(UV * 40.0) - 0.5) * 0.2;
		wet_here = max(smoothstep(-0.2, 0.04, line) * clamp(surface.y * 3.0, 0.0, 1.0),
				hair_here * smoothstep(0.0, 0.35, surface.y));
		// Up to where the water came, and a little further where the cloth drew it up.
		float waded = fract(surface.w) / 0.99;
		float tide = floor(surface.w) * 0.01 - height
				+ (brush_noise(UV * 40.0) - 0.5) * 0.05;
		float dipped = smoothstep(-0.02, 0.015, tide);
		wet_here = max(wet_here, dipped * smoothstep(0.0, 0.5, waded));
		float brightness = dot(paint, vec3(0.299, 0.587, 0.114));
		// Skin isn't porous: water only puts a sheen on it. Told apart by
		// its colour (warm, middling bright, a little saturated: not the
		// cream shirt, the brown trousers or the crimson scarf), and the
		// twins' faces are skin all over.
		float most = max(paint.r, max(paint.g, paint.b));
		float hue_warm = step(paint.b, paint.g) * step(paint.g, paint.r);
		float saturated = (most - min(paint.r, min(paint.g, paint.b))) / max(most, 0.001);
		float skin = twin_cheeks ? 1.0 : hue_warm * smoothstep(0.18, 0.28, saturated)
				* (1.0 - smoothstep(0.55, 0.65, saturated)) * smoothstep(0.22, 0.32, brightness);
		skin *= 1.0 - hair_here;
		vec3 deeper = max(mix(vec3(brightness), paint, 1.0 + wet_richness), vec3(0.0));
		float darker = mix(wet_darkening, wet_hair_darkening, hair_here) * (1.0 - skin);
		paint = mix(paint, mix(deeper, paint, skin) * (1.0 - darker), wet_here);
		skin_here = skin;
		float streaming = max(clamp(surface.y - 1.0, 0.0, 1.0),
				dipped * smoothstep(0.7, 1.0, waded));
		if (streaming > 0.0) {
			// Laid on from the side the surface faces, in the body's own space, so
			// it runs down whatever the paint's layout is.
			bool sideways = abs(shell_facing.x) > abs(shell_facing.z);
			vec2 on = vec2(sideways ? shell_point.z : shell_point.x, height);
			float water = water_on(on);
			float slip = 0.0012;
			running = vec3(water, water_on(on + vec2(slip, 0.0)) - water,
					water_on(on + vec2(0.0, slip)) - water) * vec3(streaming, 1.0, 1.0);
			// A drop darkens what is under it, and bends the light round its foot.
			paint *= 1.0 - 0.3 * running.x;
		}
	}
	LIGHT_VERTEX += normalize(true_normal) * face_shadow_lift * on_face;
	ALBEDO = paint * base_tint.rgb;
	// No metal and no glossy reflections: the look's highlight is our own.
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// AO only scales the ambient and reflected light, never the lamps.
	AO = ambient_strength * (1.0 - 0.25 * seen_inside);
	AO_LIGHT_AFFECT = 0.0;
}



// Short painted strokes at [param uv], 0 to 1: noise stretched along one
// slanting way, at two sizes.
float brush_strokes(vec2 uv) {
	vec2 at = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (uv * brush_scale);
	at.x /= max(brush_stretch, 1.0);
	return brush_noise(at) * 0.65 + brush_noise(at * 2.3 + 7.1) * 0.35;
}


// How lit a point is, 0 to 1, from the cosine between surface and light: a
// staircase of [bands] soft-edged steps starting at the threshold, each edge
// [param softness] soft.
float steps(float facing, float softness) {
	float lit = 0.0;
	float count = float(max(bands, 1));
	for (int i = 0; i < max(bands, 1); i++) {
		float edge = mix(shadow_threshold, 1.0, float(i) / count);
		lit += smoothstep(edge - softness, edge + softness, facing);
	}
	return lit / count;
}


void light() {
	vec3 shading = normalize(shade_normal);
	float facing = dot(shading, LIGHT);
	// Painted strokes push the edge of the light back and forth, except on a
	// face. Inside clothes it's always shade.
	float stroke = (brush_strokes(UV) - 0.5) * brush_strength * (1.0 - on_face);
	float edge_soft = mix(shadow_softness, face_softness, on_face);
	float lit = steps(facing + stroke, edge_soft) * (1.0 - seen_inside);
	// Cast shadows cut cleanly too. Sun and moon shadows come in ATTENUATION
	// alone; lamps also fade with distance there, which should stay smooth.
	float reach = 1.0;
	if (LIGHT_IS_DIRECTIONAL) {
		lit *= smoothstep(0.5 - edge_soft - 0.05, 0.5 + edge_soft + 0.05, ATTENUATION);
	} else {
		reach = ATTENUATION;
	}
	vec3 light = LIGHT_COLOR / PI;
	if (light_cap > 0.0) {
		light /= max(1.0, max(light.r, max(light.g, light.b)) / light_cap);
	}
	light *= reach;
	float form = 1.0 - lit_falloff * (1.0 - clamp(facing, 0.0, 1.0));
	vec3 response = mix(shadow_color.rgb, vec3(form), lit);
	vec3 half_way = normalize(VIEW + LIGHT);
	if (gentle_skin) {
		float turn = dot(normalize(skin_normal), LIGHT);
		float open_sky = LIGHT_IS_DIRECTIONAL ? smoothstep(0.1, 0.9, ATTENUATION) : 1.0;
		float day = smoothstep(-0.22, 0.52, turn) * open_sky;
		float high = 1.0 - 0.42 * (1.0 - smoothstep(0.1, 0.98, turn));
		response = mix(vec3(0.38, 0.39, 0.58), vec3(high), day);
		// Blood shows where the light runs out.
		response *= mix(vec3(1.0), vec3(1.07, 0.94, 0.92), 4.0 * day * (1.0 - day));
		float sheen = pow(max(0.0, dot(normalize(skin_normal), half_way)), 14.0);
		SPECULAR_LIGHT += light * day * sheen * 0.016 * vec3(1.0, 0.72, 0.48) * (1.0 - wet_here);
	}
	if (skin_finish.x > 0.0) {
		float shadow = LIGHT_IS_DIRECTIONAL ? smoothstep(0.05, 0.95, ATTENUATION) : 1.0;
		float wrap = clamp((dot(skin_normal, LIGHT) + 0.26) / 1.26, 0.0, 1.0);
		vec3 soft = mix(shadow_color.rgb * 0.75, vec3(1.16), wrap * shadow);
		response = mix(response, soft, skin_finish.x * 0.86);
		float sheen = pow(max(0.0, dot(skin_normal, half_way)), 17.0);
		SPECULAR_LIGHT += light * shadow * sheen * skin_finish.x * skin_finish.y
				* vec3(1.0, 0.81, 0.66);
	}
	DIFFUSE_LIGHT += light * response;

	// A small hard highlight, only where lit. Faded where the shading is
	// rounded: on a column a highlight runs its whole height, a light streak
	// down the body, and placed by the real facing instead it speckles every
	// lump of a Meshy body like plastic (#682).
	if (cornea.w > 0.0) {
		float reflection = pow(max(0.0, dot(cornea.xyz, half_way)), 145.0);
		SPECULAR_LIGHT += light * lit * reflection * cornea.w * 0.17;
	}
	float size = mix(specular_size, specular_size * mix(0.35, 0.2, hair_here), wet_here);
	float softness = mix(specular_softness, specular_softness * 0.5, wet_here);
	// Wet hair clumps into strands: its highlight follows the strands' own
	// lumps, not the smooth shape the hair is lit as.
	vec3 shining = normalize(mix(shading, normalize(true_normal), 0.5 * wet_here * hair_here));
	float shine = smoothstep(1.0 - size - softness, 1.0 - size + softness, dot(shining, half_way));
	// Not on a wet face: the hard spot on the rounded shading drew an upright panel
	// with ruled edges down a wet forehead, like a strip of paper (#1031). There
	// it follows the skin's own curve and has no edge. Dry faces are left as they
	// were: there the spot barely shows, and a glow would brighten skin in the
	// sun and light the inside of an open mouth. The eyes keep their own.
	float glow = pow(max(0.0, dot(normalize(true_normal), half_way)), face_shine_focus);
	shine = mix(shine, glow * (1.0 - cornea.w), on_face * wet_here);
	// The same on wet hair, where the hard spot lay in flat patches (#1033).
	float wet_lock = pow(max(0.0, dot(normalize(true_normal), half_way)), hair_shine_focus);
	float wet_locks = head_hair * wet_here;
	shine = mix(shine, wet_lock * hair_lock_shine, wet_locks);
	// Water is glossy whatever shape is under it, the face's soft skin too.
	shine *= (1.0 - round_form * (1.0 - 0.7 * wet_here)) * (1.0 - skin_finish.x * (1.0 - wet_here));
	float wet_gloss = mix(mix(wet_shine, wet_skin_shine, skin_here), wet_hair_shine, head_hair);
	float gloss = mix(surface.x, wet_gloss, wet_here);
	// Tinted on wet hair: a white gleam over red hair read as frost (#1033).
	vec3 own = ALBEDO / max(max(ALBEDO.r, ALBEDO.g), max(ALBEDO.b, 0.02));
	SPECULAR_LIGHT += light * shine * specular_strength * gloss * lit
			* mix(vec3(1.0), own, wet_locks * hair_shine_tint);

	if (running.x > 0.01) {
		// Water's own highlight: small, hard and white, off the drop's own curve,
		// whatever the cloth under it is doing.
		vec3 bent = normalize(normalize(true_normal) - vec3(running.y, running.z, 0.0) * 1.4);
		float spark = pow(max(0.0, dot(bent, half_way)), 42.0);
		float edge_lit = 0.16 * pow(1.0 - clamp(dot(bent, VIEW), 0.0, 1.0), 2.0);
		SPECULAR_LIGHT += light * (spark * 0.55 + edge_lit) * running.x * (1.0 - seen_inside);
	}

	// The rim: the edge seen side-on, on the side the light reaches.
	float edge_on = 1.0 - clamp(dot(normalize(true_normal), VIEW), 0.0, 1.0);
	float rim = smoothstep(1.0 - rim_width - 0.03, 1.0 - rim_width + 0.03, edge_on);
	// On clothes, only where the cloth runs with the body's round: a fold or
	// crumple turned side-on catches it in pale patches on dark cloth (#278).
	rim *= mix(1.0, smoothstep(0.4, 0.8, dot(normalize(true_normal), shading)), cloth);
	// Only where the surface itself faces the light, and as more light on the
	// paint rather than cream laid over it: added on top, a broad panel
	// turned side-on (a trouser leg, a coat's front edge) showed as a pale
	// band on dark cloth (#682).
	rim *= smoothstep(0.0, 0.3, dot(normalize(true_normal), LIGHT));
	rim *= 1.0 + wet_here * hair_here * wet_hair_rim;
	DIFFUSE_LIGHT += light * rim_color.rgb * rim * rim_strength * lit;
}
