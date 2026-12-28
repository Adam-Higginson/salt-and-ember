// The foliage and ground cover of the home island (Quaternius Stylized
// Nature kit, drawn through MultiMeshes by IslandPlants). It does three
// things the kit's own material can't:
// - recolours the kit's leaf "colour masks" (flat red blobs) to the island's
//   olive, darker at the foot and lighter at the top, a little different for
//   every plant, so a hillside of bushes isn't one flat green;
// - tints the green leaf and grass textures towards the same olive;
// - moves in the shared wind (the Wind autoload's global uniforms, #270): the
//   whole plant bends downwind, more the higher up a point is, so its foot
//   never moves; a gust leans it further and it springs back; it sways to its
//   own beat (a phase from where it stands); its leaves flutter. The sums are
//   the same as IslandWind.offset() (scripts/terrain/island_wind.gd), which
//   the tests check: change both together.
// Its rim glow takes the sun's shadow (shaded_rim_light.gdshaderinc, #639), so
// leaves deep in a wood or under a cliff don't glow sunset gold.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/shaded_rim_light.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
// The texture is a flat colour mask: draw the olive instead of its colour.
uniform bool flat_leaf = false;
uniform vec3 leaf_light : source_color = vec3(0.50, 0.54, 0.25);
uniform vec3 leaf_dark : source_color = vec3(0.29, 0.37, 0.20);
// Multiplies the texture's own colours (bark stays white, grass is olive).
uniform vec4 tint : source_color = vec4(1.0);
// The texture is a leaf or grass atlas with leaves of every colour (blue, red,
// green): take only how light each part is, and colour it olive.
uniform bool mono = false;
// The texture holds bark and leaves together (the Meshy wind-bent tree): its
// green parts are leaves, coloured olive by how light they are; the rest is
// bark and keeps its colour.
uniform bool green_leaves = false;
// With green_leaves: leave the painted leaves out altogether (the landmark
// trees' crowns are leaf cards instead, #306), keeping the bark.
uniform bool drop_leaves = false;
// Whether the texture's alpha cuts the shape out (leaves), and where.
uniform bool cut = true;
uniform float cutoff = 0.5;
// One of our own plants (tools/props/home_props.py): its colours are in its vertices.
uniform bool painted = false;
// The model's height in its own units, so the sway knows how far up a point is.
uniform float model_height = 1.0;
// Where its foot is in those units, for a model not made standing on nothing.
uniform float model_base = 0.0;
// The wind's motion (see IslandWind): how far the top leans downwind per
// metre of height in a breeze (strength 1), how much further a full gust
// leans it, how far it sways about that, and how fast; how far and how fast
// the leaves flutter.
group_uniforms wind;
uniform float bend = 0.05;
uniform float gust_bend = 0.06;
uniform float swing = 0.03;
uniform float swing_speed = 1.1;
uniform float flutter = 0.05;
// How far a gust leans it as it crosses the ground, plant after plant (0 leaves it out).
uniform float sweep = 0.0;
group_uniforms parting;
// Parts round the feet that have just gone by, and springs back (PlantParting): how far over
// it goes (0 is off), and the feet, with how hard each still pushes in w.
uniform float parts = 0.0;
uniform float parts_within = 0.95;
uniform vec4 treads[12];
uniform float flutter_speed = 7.0;
group_uniforms;
// The wind is shared with everything else (the Wind autoload).
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

// Leaves thin out when they are between the camera and the player (#635).
// Bark and rock leave this off. See foliage_fade.gdshaderinc.
uniform bool fades = false;
// All of the plant thins out, not only what looks like a leaf.
uniform bool fades_whole = false;
// All of it thinned out by this much, dotted as the leaves are: a stump in the way of a fight.
uniform float thinned = 0.0;
#include "res://shaders/foliage_fade.gdshaderinc"

varying float v_frac;
varying float v_rand;
varying vec3 v_world;

// How far a point moves, in world space: IslandWind.offset().
vec3 wind_offset(float frac, float height, float phase, float time, vec3 leaf) {
	float shape = frac * frac;
	float wave = sin(time * swing_speed + phase) * 0.65
			+ sin(time * swing_speed * 0.47 + phase * 1.9) * 0.35;
	float lean = wind_strength * (bend + gust_bend * wind_gust + swing * wave * (0.6 + wind_gust));
	vec2 push = wind_direction * lean * height * shape;
	float drop = dot(push, push) / (2.0 * max(height, 0.5));
	float flick = sin(time * flutter_speed + phase * 3.0 + dot(leaf, vec3(1.7, 1.1, 1.3)) * 2.3);
	float leaf_move = flick * flutter * wind_strength * smoothstep(0.25, 1.0, frac)
			* min(height, 4.0) * 0.25;
	return vec3(push.x - wind_direction.y * leaf_move, -drop + leaf_move * 0.5,
			push.y + wind_direction.x * leaf_move);
}

// How far a point is pushed aside by the feet, in world space.
vec3 parting_offset(vec3 origin, vec3 point, float frac, float height) {
	// Each frond goes its own way a little, so a broad clump opens instead of tipping over.
	vec2 stands = mix(origin.xz, point.xz, 0.55);
	vec2 push = vec2(0.0);
	// Trodden on, it goes down rather than out.
	float press = 0.0;
	for (int i = 0; i < 12; i++) {
		vec2 off = stands - treads[i].xz;
		float away = length(off);
		float level = 1.0 - smoothstep(0.7, 1.5, abs(origin.y - treads[i].y));
		push += off / max(away, 0.08) * treads[i].w * level * smoothstep(0.0, 0.4, away)
				* (1.0 - smoothstep(parts_within * 0.3, parts_within, away));
		press = max(press, treads[i].w * level
				* (1.0 - smoothstep(0.1, 0.6, length(origin.xz - treads[i].xz))));
	}
	float up = frac * height;
	vec3 offset = vec3(0.0, -press * 0.5 * up, 0.0);
	float hard = length(push);
	if (hard > 0.001) {
		float angle = min(hard, 1.0) * parts * (0.35 + 0.65 * frac) * (1.0 - press * 0.65);
		offset += vec3(push.x / hard * sin(angle), cos(angle) - 1.0, push.y / hard * sin(angle)) * up;
	}
	return offset;
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_frac = clamp((VERTEX.y - model_base) / max(model_height, 0.001), 0.0, 1.0);
	// Each plant's own number, from where it stands: its colour and its beat.
	v_rand = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float height = model_height * length(MODEL_MATRIX[1].xyz);
	vec3 moved = wind_offset(v_frac, height, v_rand * TAU, TIME, VERTEX);
	if (sweep > 0.0) {
		float along = dot(origin.xz, wind_direction);
		float wave = sin(along * 0.42 - TIME * 1.7 + sin(along * 0.13 + TIME * 0.31) * 2.0);
		wave = smoothstep(-0.2, 1.0, wave) * wind_strength * (0.6 + 0.6 * wind_gust);
		moved.xz += wind_direction * wave * sweep * height * v_frac * v_frac;
	}
	if (parts > 0.0) {
		moved += parting_offset(origin, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, v_frac, height);
	}
	// Into the plant's own frame (a windswept tree is stretched unevenly).
	VERTEX += inverse(mat3(MODEL_MATRIX)) * moved;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(albedo_texture, UV);
	// Which parts are leaves: all of a leaf or grass texture, the green of a
	// bark-and-leaves one, none of bark.
	if (fades && (fades_whole || flat_leaf || mono || painted || (green_leaves && !drop_leaves
			&& smoothstep(0.0, 0.06, t.g - max(t.r * 0.9, t.b)) > 0.5))
			&& foliage_fade_drops(v_world, FRAGCOORD.xy)) {
		discard;
	}
	if (thinned > 0.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy,
			vec2(0.06711056, 0.00583715)))) < thinned) {
		discard;
	}
	if (cut) {
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = cutoff;
	}
	vec3 colour;
	if (painted) {
		colour = pow(COLOR.rgb, vec3(2.2)) * mix(0.86, 1.14, v_rand);
		colour = mix(colour, colour * vec3(1.12, 1.0, 0.78), fract(v_rand * 7.0) * 0.6);
	} else if (flat_leaf) {
		colour = mix(leaf_dark, leaf_light, smoothstep(0.1, 0.95, v_frac));
		colour *= mix(0.86, 1.14, v_rand);
		// Some plants lean yellow, some cool.
		colour = mix(colour, colour * vec3(1.12, 1.0, 0.78), fract(v_rand * 7.0) * 0.6);
	} else if (green_leaves) {
		float light = dot(t.rgb, vec3(0.3, 0.59, 0.11));
		float leaf = smoothstep(0.0, 0.06, t.g - max(t.r * 0.9, t.b));
		// Keep only the bark: warm, redder than it is green or blue.
		if (drop_leaves && (leaf > 0.5 || t.r < t.g * 1.05 || t.r < t.b * 1.1)) {
			discard;
		}
		vec3 olive = mix(leaf_dark, leaf_light, smoothstep(0.15, 0.65, light));
		olive *= mix(0.92, 1.08, v_rand);
		vec3 bark = t.rgb * vec3(0.85, 0.8, 0.78);
		colour = mix(bark, olive, leaf);
	} else if (mono) {
		float light = dot(t.rgb, vec3(0.3, 0.59, 0.11));
		colour = mix(leaf_dark, leaf_light, smoothstep(0.08, 0.6, light));
		colour *= mix(0.88, 1.12, v_rand);
	} else {
		colour = t.rgb * tint.rgb * mix(0.9, 1.1, v_rand);
	}
	ALBEDO = colour;
	// A lift so the foliage never sinks into the shaded terrain, and a warm
	// glow where the sun grazes its edge.
	EMISSION = colour * 0.04;
	shaded_rim = 0.2;
	shaded_rim_tint = 0.4;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	shaded_specular = SPECULAR;
	shaded_backlight = (flat_leaf || green_leaves || painted) ? colour * 0.3 : vec3(0.0);
}
