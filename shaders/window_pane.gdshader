// A lit cottage window seen from outside at dusk (#306): glass in panes
// between dark timber bars inside a frame, each pane a little different in
// brightness (old glass, and the room behind it), warmest low in the middle
// where the fire is, a curtain drawn across one pane, and the room's far wall
// and ceiling falling into shadow behind the glass so it reads as a room,
// not a lamp. It glows: the room is lit, the dusk outside isn't. Drawn on a
// flat pane set into the model's window opening.
shader_type spatial;
render_mode unshaded, cull_back;

// How many panes across and down.
uniform ivec2 panes = ivec2(2, 2);
// The frame's and bars' width, as a share of the window's width.
uniform float frame = 0.07;
uniform float bar = 0.045;
uniform vec3 frame_color : source_color = vec3(0.35, 0.27, 0.29);
// Amber glass (#CA8955) and the brightest pane (#FFD194) on screen.
uniform vec3 glass_color : source_color = vec3(0.79, 0.54, 0.33);
uniform vec3 hot_color : source_color = vec3(1.0, 0.82, 0.58);
uniform vec3 shadow_color : source_color = vec3(0.32, 0.18, 0.14);
uniform float glow = 1.6;
// Which pane has the curtain (counting from the top left), and how far
// across it it's drawn; a negative pane means none.
uniform int curtain_pane = 1;
uniform float curtain_reach = 0.55;
uniform vec3 curtain_color : source_color = vec3(0.72, 0.42, 0.32);
// A seed, so each window's panes vary differently.
uniform float seed = 0.0;
// How much the light breathes, like a fire.
uniform float flicker = 0.06;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	// The frame round the outside.
	float in_frame = step(frame, uv.x) * step(uv.x, 1.0 - frame)
			* step(frame, uv.y) * step(uv.y, 1.0 - frame);
	vec2 inner = (uv - frame) / (1.0 - 2.0 * frame);
	vec2 cell = inner * vec2(panes);
	vec2 pane = floor(cell);
	vec2 local = fract(cell);
	// The bars between panes.
	vec2 bar_uv = bar * vec2(panes) / (1.0 - 2.0 * frame);
	float in_glass = step(bar_uv.x * 0.5, local.x) * step(local.x, 1.0 - bar_uv.x * 0.5)
			* step(bar_uv.y * 0.5, local.y) * step(local.y, 1.0 - bar_uv.y * 0.5);
	// The room behind: lit warm low in the middle (the fire), the ceiling and
	// the far corners in shadow.
	float fire = exp(-pow(length((inner - vec2(0.5, 0.95)) * vec2(1.4, 1.1)), 2.0) * 2.2);
	float ceiling = smoothstep(0.35, 0.0, inner.y);
	vec3 room = mix(glass_color, hot_color, fire);
	room = mix(room, shadow_color, ceiling * 0.65);
	room = mix(room, shadow_color, smoothstep(0.35, 0.5, abs(inner.x - 0.5)) * 0.35);
	// Each pane's old glass a little brighter or duller.
	room *= 0.82 + 0.3 * hash(pane);
	// A soft shadow inside the frame, so the glass sits back in the wall.
	float edge = min(min(inner.x, 1.0 - inner.x), min(inner.y, 1.0 - inner.y));
	room *= mix(0.55, 1.0, smoothstep(0.0, 0.12, edge));
	// The curtain, gathered at one side of its pane.
	int index = int(pane.y) * panes.x + int(pane.x);
	if (index == curtain_pane && local.x < curtain_reach) {
		float folds = 0.8 + 0.2 * sin(local.x * 40.0 + seed);
		vec3 cloth = curtain_color * folds * mix(0.6, 1.0, fire);
		room = mix(room, cloth, smoothstep(curtain_reach, curtain_reach - 0.05, local.x));
	}
	room *= 1.0 + flicker * sin(TIME * 7.0 + seed * 3.0) * sin(TIME * 2.3 + seed);
	vec3 colour = mix(frame_color, room * glow, in_frame * in_glass);
	ALBEDO = colour;
}
