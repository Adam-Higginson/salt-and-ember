// The home island's Meshy buildings and props up close (#306). Meshy paints
// each model with one 2048-pixel colour texture and no other maps, spread
// over a whole cottage, so at a metre and a half every pixel is about a
// centimetre and the walls smear. This draws the same texture with:
// - depth: a height read from the texture's own brightness (light stones and
//   tiles high, dark mortar and gaps low), used for steep parallax mapping so
//   the joints sit back in the wall as you move, and for a bump normal;
// - crispness: a fine painted grain in world space, faded in within
//   [detail_near] metres, so close surfaces don't go soft;
// - lit windows: the texture's glass (dark blue-grey pixels) glows warm and
//   uneven, as a room lit by a fire, scaled by [window_glow].
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
// Depth: how deep the brightest-to-darkest range reads (as a share of the
// texture's width), and how many steps the parallax search takes.
uniform float depth_scale : hint_range(0.0, 0.05) = 0.003;
uniform int depth_steps : hint_range(1, 32) = 12;
uniform float bump_strength : hint_range(0.0, 8.0) = 2.5;
// Grain: metres per repeat, strength, and the distances it fades out over.
uniform sampler2D detail_noise : filter_linear_mipmap, repeat_enable;
uniform float detail_tile = 0.7;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.12;
uniform vec2 detail_near = vec2(3.0, 9.0);
// Windows: how strongly they glow (0 is off), their colours, and how the
// glass is told from everything else.
uniform float window_glow : hint_range(0.0, 4.0) = 0.0;
uniform vec3 window_color : source_color = vec3(0.8, 0.45, 0.2);
uniform vec3 window_hot : source_color = vec3(1.0, 0.76, 0.45);
uniform float window_flicker = 0.06;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float height_at(vec2 uv) {
	vec3 c = textureLod(albedo_texture, uv, 0.0).rgb;
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	// The black between the texture's islands reads as the top, so the
	// search never steps off an island into it (black seams).
	return lum < 0.004 ? 1.0 : lum;
}

// How much a colour looks like the models' glass: dark, bluer than red
// (judged on the picture's own sRGB values, as it was painted).
float glassiness(vec3 linear) {
	vec3 c = pow(max(linear, vec3(0.0)), vec3(1.0 / 2.2));
	return smoothstep(0.02, 0.08, c.b - c.r) * smoothstep(0.12, 0.2, c.b)
			* smoothstep(0.5, 0.4, c.r);
}

void fragment() {
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(detail_near.x, detail_near.y, dist);
	vec2 uv = UV;
	// Steep parallax: step along the view in the texture's own space until
	// below the surface the brightness describes. Only up close.
	if (near > 0.0 && depth_scale > 0.0) {
		vec3 view_ts = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, -BINORMAL), dot(VIEW, NORMAL)));
		float layers = float(depth_steps);
		vec2 shift = view_ts.xy / max(view_ts.z, 0.25) * depth_scale * near / layers;
		float layer = 1.0 / layers;
		float depth = 0.0;
		float surface = 1.0 - height_at(uv);
		vec2 start = uv;
		for (int i = 0; i < depth_steps && depth < surface; i++) {
			uv -= shift;
			depth += layer;
			surface = 1.0 - height_at(uv);
		}
		// Never off the island, and never on the glass (it's flat).
		vec3 landed = textureLod(albedo_texture, uv, 0.0).rgb;
		if (dot(landed, vec3(1.0)) < 0.012 || glassiness(landed) > 0.0) {
			uv = start;
		}
	}
	vec4 tex = texture(albedo_texture, uv);
	vec3 base = tex.rgb * tint.rgb;
	// Grain, in world space so it doesn't stretch with Meshy's islands.
	vec3 w = pow(abs(world_normal), vec3(4.0));
	w /= w.x + w.y + w.z;
	float grain = texture(detail_noise, world_pos.zy / detail_tile).r * w.x
			+ texture(detail_noise, world_pos.xz / detail_tile).r * w.y
			+ texture(detail_noise, world_pos.xy / detail_tile).r * w.z;
	base *= 1.0 + (grain - 0.5) * 2.0 * detail_strength * near;
	// The bump, from the brightness either side.
	vec2 texel = 1.0 / vec2(textureSize(albedo_texture, 0));
	float hx = height_at(uv + vec2(texel.x, 0.0)) - height_at(uv - vec2(texel.x, 0.0));
	float hy = height_at(uv + vec2(0.0, texel.y)) - height_at(uv - vec2(0.0, texel.y));
	NORMAL_MAP = normalize(vec3(-hx * bump_strength, -hy * bump_strength, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	// The windows.
	float glass = glassiness(tex.rgb) * step(0.001, window_glow);
	if (glass > 0.0) {
		vec2 cell = floor(world_pos.xz * 3.0 + world_pos.y * 2.0);
		float pane = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float low = 0.5;
		vec3 light = mix(window_color, window_hot, clamp(pane * 0.6 + low * 0.4, 0.0, 1.0));
		light *= 1.0 + window_flicker * sin(TIME * 7.0 + cell.x) * sin(TIME * 2.3 + cell.y);
		EMISSION = light * glass * window_glow;
		base = mix(base, light * 0.3, glass);
	}
	ALBEDO = base;
	ROUGHNESS = 0.9;
}
