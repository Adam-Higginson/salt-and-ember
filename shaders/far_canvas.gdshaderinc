// The body of the far ships' sailcloth, shared by far_canvas.gdshader and
// far_canvas_clear.gdshader.

global uniform float wind_strength;
global uniform float wind_gust;
global uniform vec2 wind_direction;
uniform vec3 cloth_tint : source_color;
uniform float sunlight = 0.35;
uniform bool streamer = false;
varying float fold;
varying vec2 sail_at;

void vertex() {
	// Values in hull lengths. The painter's mask is attached to the mesh.
	float loose = UV.x;
	float gust = min(wind_strength, 1.45) * (0.55 + 0.45 * wind_gust);
	float phase = TIME * 2.4 + MODEL_MATRIX[3].x * 0.12 + VERTEX.y * 17.0;
	if (streamer) {
		VERTEX.x += 0.024 * sin(phase * 2.9 - 8.6 * loose) * loose * gust;
		VERTEX.y += loose * (0.018 * sin(phase * 1.4 - 6.5 * loose) * gust - 0.018);
	} else {
		vec3 wind = vec3(wind_direction.x, 0.0, wind_direction.y);
		vec3 local = vec3(dot(wind, normalize(MODEL_MATRIX[0].xyz)), 0.0,
				dot(wind, normalize(MODEL_MATRIX[2].xyz)));
		VERTEX += local * loose * gust * (0.017 + 0.009 * sin(phase + VERTEX.x * 16.0));
	}
	sail_at = vec2(VERTEX.x + VERTEX.z, VERTEX.y);
	fold = 0.71 + 0.29 * loose;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = cloth_tint * fold;
	if (!streamer) {
		// Break the light into warm, broad strokes fixed to the billowing cloth.
		float edge = sin(sail_at.x * 38.0 + sail_at.y * 19.0)
				+ 0.3 * sin(sail_at.y * 95.0);
		float wash = smoothstep(0.81, 0.87, fold + edge * 0.052);
		ALBEDO *= mix(vec3(0.78, 0.55, 0.53), vec3(1.0, 0.96, 0.91), wash);
	}
	EMISSION = ALBEDO * sunlight;
	ROUGHNESS = 1.0;
}
