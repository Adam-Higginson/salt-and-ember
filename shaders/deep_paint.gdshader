// Whatever is solid in the Grave: lanterns, chains, fish, the giant. Painted
// in vertex colours (tools/props/grave_props.py) and lit by deep_sea.gdshaderinc.
// It can also move: things hang and [sway], fish [wriggle], a manta [flap]s.
// UV.x is how far along the body (or out along the wing) a point is.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://shaders/deep_sea.gdshaderinc"

uniform float sway = 0.0;
uniform float wriggle = 0.0;
uniform float wriggle_speed = 6.0;
uniform float flap = 0.0;
uniform float flap_speed = 1.1;
// 1: its glass, with what's left of a flame inside.
uniform float glass = 0.0;
// 1 for whatever swims about: its beat can't come from where it is, or it would
// change every time it moved.
uniform float roams = 0.0;
// 0 shows only its shape against the water.
uniform float detail = 1.0;
// How much of a shadow it is, 1 for nothing but its shape against the light.
uniform float gloom = 0.0;
// How lit from inside the glass is, for one drawn by itself. In a crowd it's
// the first number of INSTANCE_CUSTOM.
instance uniform float ember = 0.0;
// How much of every flame shows, 0 to 1: they come up slowly under the boat.
uniform float kindled = 1.0;

varying vec3 at;
varying vec3 way_out;
varying float flame;
varying float beat;
varying vec3 lamp;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	beat = fract(sin(dot(home, vec3(12.99, 78.23, 37.7))) * 4375.85) * TAU;
	if (roams > 0.0) {
		beat = float(INSTANCE_ID) * 2.39996;
	}
	flame = (ember + INSTANCE_CUSTOM.x) * kindled;
	if (sway > 0.0) {
		// Hung from its ring, turning on it.
		float a = sin(TIME * 0.42 + beat) * sway;
		float b = sin(TIME * 0.31 + beat * 1.7) * sway;
		vec3 p = VERTEX - vec3(0.0, 0.33, 0.0);
		p.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p.xy;
		p.zy = mat2(vec2(cos(b), sin(b)), vec2(-sin(b), cos(b))) * p.zy;
		VERTEX = p + vec3(0.0, 0.33, 0.0);
	}
	VERTEX.x += sin(TIME * wriggle_speed - UV.x * 5.0 + beat) * UV.x * UV.x * wriggle;
	float stroke = TIME * flap_speed + beat;
	VERTEX.y += (sin(stroke - UV.x * 1.5) * pow(UV.x, 1.5) + sin(stroke) * -0.12) * flap;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way_out = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	lamp = lamp_light(at, way_out);
}

void fragment() {
	vec3 sight = normalize(at - CAMERA_POSITION_WORLD);
	vec3 normal = normalize(way_out);
	normal *= dot(normal, sight) > 0.0 ? -1.0 : 1.0;
	vec3 paint = COLOR.rgb * mix(0.82, 1.2, brushed(at * 9.0));
	vec3 c = mix(vec3(0.006, 0.014, 0.034), deep_light(at, normal, sight, paint) + paint * lamp, detail);
	float gutter = 0.7 + 0.2 * sin(TIME * 1.3 + beat) + 0.1 * sin(TIME * 4.1 + beat * 3.0);
	vec3 own = vec3(0.0);
	if (glass > 0.0) {
		float face_on = clamp(dot(normal, -sight), 0.0, 1.0);
		vec3 fire = mix(vec3(0.85, 0.16, 0.03), vec3(1.0, 0.66, 0.24), pow(face_on, 1.6));
		c *= 1.0 - clamp(flame * gutter, 0.0, 1.0);
		own = fire * 2.6 * clamp(flame * gutter, 0.0, 1.0);
		c += vec3(0.045, 0.11, 0.13) * pow(1.0 - face_on, 4.0) * (1.0 - flame);
	} else {
		// The ironwork round a flame catches it.
		own = paint * vec3(1.0, 0.46, 0.14) * flame * gutter * 1.5;
	}
	ALBEDO = through_water(c, at, CAMERA_POSITION_WORLD) * (1.0 - gloom)
			+ own * glow_through(distance(at, CAMERA_POSITION_WORLD));
}
