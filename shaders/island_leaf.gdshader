// The foliage and ground cover of the home island (Quaternius Stylized
// Nature kit, drawn through MultiMeshes by IslandPlants). It does three
// things the kit's own material can't:
// - recolours the kit's leaf "colour masks" (flat red blobs) to the island's
//   olive, darker at the foot and lighter at the top, a little different for
//   every plant, so a hillside of bushes isn't one flat green;
// - tints the green leaf and grass textures towards the same olive;
// - moves in the shared wind (the Wind autoload's global uniforms), more the
//   higher up the plant, each plant to its own beat.
shader_type spatial;
render_mode cull_disabled;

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
// Whether the texture's alpha cuts the shape out (leaves), and where.
uniform bool cut = true;
uniform float cutoff = 0.5;
// The model's height in its own units, so the sway knows how far up a point is.
uniform float model_height = 1.0;
// How far the top of a plant swings, per metre of height.
uniform float sway = 0.03;
uniform float flutter = 0.012;
// The wind is shared with everything else (the Wind autoload).
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;
uniform float gustiness = 0.35;

varying float v_frac;
varying float v_rand;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float scale = length(MODEL_MATRIX[1].xyz);
	float up_m = max(VERTEX.y, 0.0) * scale;
	v_frac = clamp(VERTEX.y / max(model_height, 0.001), 0.0, 1.0);
	v_rand = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float moves = smoothstep(0.08, 1.0, v_frac);
	moves *= moves;
	float beat = origin.x * 0.37 + origin.z * 0.51;
	float swing = sin(TIME * 0.55 + beat) * 0.7 + sin(TIME * 0.23 + beat * 1.7) * 0.3;
	vec2 blowing = wind_direction;
	float gust = mix(sin(dot(origin.xz, blowing) * 0.05 - TIME * 0.25) * 0.5 + 0.5, wind_gust, 0.4);
	vec2 push = blowing * (0.3 + gust * gustiness + swing * 0.55) * wind_strength * sway * up_m * moves;
	float shiver = sin(TIME * 1.1 + VERTEX.x * 0.9 + VERTEX.z * 1.1 + beat) * 0.5;
	vec3 world_push = vec3(push.x, 0.0, push.y)
			+ vec3(shiver, 0.0, shiver) * flutter * 0.5 * up_m * moves;
	// Into the plant's own frame (it is only turned and scaled evenly).
	VERTEX += (transpose(mat3(MODEL_MATRIX)) * world_push) / (scale * scale);
	VERTEX.y += shiver * flutter * up_m * moves / scale;
}

void fragment() {
	vec4 t = texture(albedo_texture, UV);
	if (cut) {
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = cutoff;
	}
	vec3 colour;
	if (flat_leaf) {
		colour = mix(leaf_dark, leaf_light, smoothstep(0.1, 0.95, v_frac));
		colour *= mix(0.86, 1.14, v_rand);
		// Some plants lean yellow, some cool.
		colour = mix(colour, colour * vec3(1.12, 1.0, 0.78), fract(v_rand * 7.0) * 0.6);
	} else if (green_leaves) {
		float light = dot(t.rgb, vec3(0.3, 0.59, 0.11));
		float leaf = smoothstep(0.0, 0.06, t.g - max(t.r * 0.9, t.b));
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
	RIM = 0.2;
	RIM_TINT = 0.4;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	BACKLIGHT = (flat_leaf || green_leaves) ? colour * 0.3 : vec3(0.0);
}
