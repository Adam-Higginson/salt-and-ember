// The reef's stone, coral and weed (#1143): painted in the vertices, given a brush's unevenness
// here, and swayed by the water. The water's own colour and light are put on by the lens.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

// How far the tips swing, in metres. The mesh's alpha says how free each point is.
uniform float sway = 0.0;
uniform float sway_speed = 0.8;
// Where the swimmer is: weed leans out of the way.
uniform vec3 swimmer_at = vec3(0.0, 1000.0, 0.0);
uniform vec3 swimmer_flow = vec3(0.0);
uniform sampler2D brush : source_color, filter_linear_mipmap, repeat_enable;
uniform float brush_size = 0.22;
uniform float brush_depth = 0.34;
// The kit was painted for a studio: under a real sun it is a shade too pale.
uniform float shade = 0.90;
uniform float lets_light_through = 0.0;
// A solid rock: crusted on top, and seen through from inside, where only the camera ever is.
uniform float rock = 0.0;
// Growth that ducks out of the lens's way, and the box the model fills.
uniform float tuck = 0.0;
uniform vec3 bulk_middle = vec3(0.0);
uniform vec3 bulk_half = vec3(0.5);

varying vec3 v_world;
varying vec3 v_tint;
varying vec3 v_facing;

void vertex() {
	// Dots through layers of coral are a mess to look at. Each piece instead draws back into its
	// own foot, smoothly, as the lens nears it. The main camera, so that its shadow agrees.
	if (tuck > 0.5) {
		vec3 eye = (inverse(MODEL_MATRIX) * vec4(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
		float gap = length(max(abs(eye - bulk_middle) - bulk_half, vec3(0.0))) * length(MODEL_MATRIX[0].xyz);
		VERTEX *= smoothstep(0.15, 1.7, gap);
	}
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float free = COLOR.a * step(0.0001, sway);
	if (free > 0.0) {
		float beat = TIME * sway_speed + dot(world.xz, vec2(0.23, 0.31));
		vec3 swing = vec3(sin(beat) + 0.35 * sin(beat * 2.3 + world.y), 0.0,
				0.7 * cos(beat * 0.8 + 1.0) + 0.3 * sin(beat * 1.9 + world.y * 0.7));
		vec3 away = world - swimmer_at;
		float close = 1.0 - smoothstep(0.2, 1.5, length(away));
		vec3 pushed = normalize(vec3(away.x, 0.02, away.z)) * 0.45 + swimmer_flow * 0.09;
		vec3 moved = (swing * sway + pushed * close) * free;
		// What leans over also comes down.
		moved.y -= dot(moved.xz, moved.xz) * 0.35;
		world += moved;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	}
	v_world = world;
	v_facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Each one of a patch is its own shade: x lighter or darker, y warmer or cooler.
	v_tint = vec3(1.0 + INSTANCE_CUSTOM.x) * vec3(1.0 + INSTANCE_CUSTOM.y, 1.0,
			1.0 - INSTANCE_CUSTOM.y);
}

void fragment() {
	if (rock > 0.5 && !FRONT_FACING) {
		discard;
	}
	vec3 part = pow(abs(v_facing), vec3(4.0));
	part /= part.x + part.y + part.z;
	float stroke = texture(brush, v_world.zy * brush_size).r * part.x
			+ texture(brush, v_world.xz * brush_size).r * part.y
			+ texture(brush, v_world.xy * brush_size).r * part.z;
	vec3 paint = COLOR.rgb * v_tint * shade;
	paint *= 1.0 + (stroke - 0.5) * 2.0 * brush_depth;
	// Anything right up against the lens steps out of the picture, a dot at a time.
	float close_to = tuck > 0.5 ? 1.0 : smoothstep(0.6, 2.2, length(VERTEX));
	// And so does whatever comes between the lens and the swimmer.
	vec3 to_them = (VIEW_MATRIX * vec4(swimmer_at, 1.0)).xyz;
	float how_far = length(to_them);
	if (how_far < 8.0) {
		float along = dot(VERTEX, to_them) / (how_far * how_far);
		float aside = length(VERTEX - to_them * along);
		float between = smoothstep(0.0, 0.1, along) * (1.0 - smoothstep(0.90, 0.97, along));
		close_to = min(close_to, 1.0 - between * (1.0 - smoothstep(0.66, 0.9, aside)));
	}
	if (close_to < 0.999 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))
			> close_to) {
		discard;
	}
	// Stone lies in beds, and is darker down its sides than on top.
	float beds = sin((v_world.y + stroke * 0.5) * 4.2) * 0.5 + 0.5;
	float side = 1.0 - smoothstep(0.35, 0.85, abs(v_facing.y));
	paint *= mix(1.0, 0.72 + 0.50 * beds * beds, side * step(sway, 0.0001));
	if (rock > 0.5) {
		// Close to, a second, finer brush; and crusts of old pink and sand break up the green.
		float fine = texture(brush, v_world.xz * brush_size * 3.7 + v_world.y * 0.5).r;
		paint *= 0.62 + 0.76 * smoothstep(0.25, 0.75, fine);
		// Moss under water is an olive brown, not a lawn.
		float moss = clamp((paint.g - max(paint.r, paint.b)) * 5.0, 0.0, 1.0);
		paint = mix(paint, vec3(paint.g * 0.92, paint.g * 0.80, paint.b * 1.1), moss * 0.6);
		float crust = smoothstep(0.50, 0.60, texture(brush, v_world.xz * 0.27 + v_world.y * 0.15).r + (fine - 0.5) * 0.35);
		float top = smoothstep(0.25, 0.75, v_facing.y);
		paint = mix(paint, mix(vec3(0.34, 0.17, 0.19), vec3(0.46, 0.36, 0.25), stroke) * v_tint, crust * top * 0.75);
		paint *= mix(vec3(0.76, 0.82, 0.92), vec3(1.0), smoothstep(-0.2, 0.7, v_facing.y));
	}
	ALBEDO = paint;
	ROUGHNESS = 0.95;
	BACKLIGHT = paint * lets_light_through;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
