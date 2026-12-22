shader_type spatial;
// One bee, painted on a card that always faces the camera and points the way
// she is flying (BeeLine, #792). Up close there is a striped body, blurred
// wings and a dab of pollen. From across the field she is a warm dash with a
// short streak behind her, so you can tell which way the line is going.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform vec3 fur : source_color = vec3(0.98, 0.68, 0.16);
uniform vec3 dark : source_color = vec3(0.17, 0.10, 0.06);
uniform vec3 wing : source_color = vec3(1.0, 0.96, 0.86);
uniform vec3 streak : source_color = vec3(1.0, 0.80, 0.36);
/** How long the streak behind her is, in bee lengths. */
uniform float trail : hint_range(0.0, 12.0) = 4.0;
uniform float streak_strength : hint_range(0.0, 1.0) = 0.5;
/** How brightly she catches the last of the light from across the field, in
 the dusk. Close to, she is only a bee: the glow and the streak both go. */
uniform float glow : hint_range(0.0, 4.0) = 1.4;
uniform float glow_from = 5.0;
uniform float glow_full = 14.0;
/** Beyond this many metres she is drawn a little larger than life. */
uniform float grow_from = 7.0;
uniform float grow_most = 3.0;

varying vec2 spot;
varying vec4 load;
varying float beat;
varying float far;
varying float near;

void vertex() {
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz) * clamp(-middle.z / grow_from, 1.0, grow_most);
	vec3 way = (VIEW_MATRIX * vec4(INSTANCE_CUSTOM.xyz, 0.0)).xyz;
	float across = length(way.xy);
	vec2 along = across > 0.001 ? way.xy / across : vec2(1.0, 0.0);
	vec2 up = vec2(-along.y, along.x);
	// Her wings stay on top whichever way she is going.
	up *= up.y < 0.0 ? -1.0 : 1.0;
	// The card runs from the end of the streak (0) to her nose (1).
	float x = mix(-0.5 - trail, 0.5, UV.x);
	float y = 0.5 - UV.y;
	spot = vec2(x, y);
	// Coming straight at you, she has no streak to see.
	float drawn = x < -0.5 ? -0.5 + (x + 0.5) * across * across : x;
	VERTEX = middle + vec3(along * drawn * size + up * y * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	load = COLOR;
	far = smoothstep(glow_from, glow_full, -middle.z);
	near = smoothstep(1.0, 4.0, -middle.z);
	beat = INSTANCE_CUSTOM.w;
}

float blob(vec2 at, vec2 centre, vec2 size, float soft) {
	return 1.0 - smoothstep(1.0 - soft, 1.0, length((at - centre) / size));
}

void fragment() {
	float body = blob(spot, vec2(0.02, -0.06), vec2(0.36, 0.22), 0.22);
	float head = blob(spot, vec2(0.33, -0.04), vec2(0.13, 0.13), 0.25);
	float bands = smoothstep(0.1, 0.35, sin((spot.x + 0.02) * 24.0)) * step(spot.x, 0.16);
	float tip = smoothstep(-0.2, -0.32, spot.x);
	vec3 colour = mix(fur, dark, max(bands, tip));
	colour *= 0.78 + 0.5 * smoothstep(-0.28, 0.16, spot.y);
	colour = mix(colour, dark, head);
	float shape = max(body, head);

	float spread = 0.55 + 0.45 * sin(TIME * 47.0 + beat * 40.0);
	float wings = max(blob(spot, vec2(-0.06, 0.2), vec2(0.13, 0.1 + 0.2 * spread), 0.5),
			blob(spot, vec2(0.1, 0.2), vec2(0.12, 0.3 - 0.14 * spread), 0.5)) * 0.62;
	vec4 made = vec4(mix(wing, colour, shape), max(shape, wings));

	float dab = blob(spot, vec2(-0.03, -0.25), vec2(0.11, 0.1), 0.3) * load.a;
	made = vec4(mix(made.rgb, load.rgb, dab), max(made.a, dab));

	float behind = clamp((-0.3 - spot.x) / max(trail, 0.01), 0.0, 1.0);
	float line = step(spot.x, -0.3) * pow(1.0 - behind, 2.0)
			* (1.0 - smoothstep(0.0, 0.11, abs(spot.y + 0.05))) * mix(streak_strength, 0.8, far) * near;
	made = vec4(mix(streak, made.rgb, made.a), max(made.a, line));
	ALBEDO = made.rgb * (1.0 + glow * far);
	ALPHA = made.a;
}
