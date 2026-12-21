// Low painted fog on the home island (#747): soft upright cards IslandFogCards
// lays in lanes and hollows, one MultiMesh, each turned to face the camera
// round its upright. A card thickens once the storm's fog front has passed
// over it (INSTANCE_CUSTOM.r is how far it stands from the fog's origin), and
// thins near the camera so the twin and the path at her feet stay clear. It is
// lit, so a lamp still burning warms the fog round it.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled, fog_disabled;

// How far from the fog's origin its front has come, and how far behind the
// front a card takes to thicken fully, in metres (IslandFogCards sets them).
uniform float front = -1000.0;
uniform float thicken = 25.0;
// How much fog there is at all (the storm's fog dial, eased).
uniform float amount : hint_range(0.0, 2.0) = 0.0;
uniform vec4 colour : source_color = vec4(0.3, 0.4, 0.48, 1.0);
// Its own faint glow, so it reads in the dark between the lamps.
uniform vec4 glow : source_color = vec4(0.04, 0.06, 0.08, 1.0);
// How solid a card is at its thickest.
uniform float thickness : hint_range(0.0, 1.0) = 0.7;
// Nearer the camera than this it is gone, and it thickens over the next span.
uniform float clear_near = 5.0;
uniform float clear_span = 10.0;
// How softly a card meets the ground and whatever stands in it, in metres.
uniform float soft_edge = 1.2;
uniform sampler2D billows : filter_linear_mipmap, repeat_enable;
uniform float drift = 0.01;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear;

#include "res://shaders/lantern_mist.gdshaderinc"
uniform vec4 wake;
uniform vec4 draw_point;
uniform vec4 companion;
uniform float night;
varying float streamer;
varying float behind;
varying float seed;
// 1 for a card out on the water, whose mist lies thinner.
varying float water;
varying vec3 world;


void vertex() {
	streamer = INSTANCE_CUSTOM.a;
	behind = INSTANCE_CUSTOM.r;
	seed = INSTANCE_CUSTOM.g;
	water = INSTANCE_CUSTOM.b;
	// Face the camera round the card's upright.
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - centre;
	to_eye.y = 0.0;
	vec3 facing = length(to_eye) > 0.001 ? normalize(to_eye) : vec3(0.0, 0.0, 1.0);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), facing));
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	world = centre + side * VERTEX.x * wide + vec3(0.0, 1.0, 0.0) * VERTEX.y * tall;
	if (streamer > .5) {
		float gust = sin(seed * 61. + TIME * .9);
		world.x += gust * .76;
		world.y += .13 * sin(world.x * 1.5 + TIME * 1.2 + seed * 7.);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = (inverse(MODEL_MATRIX) * vec4(facing, 0.0)).xyz;
}


float parted(vec4 foot, vec3 p) {
	return 1. - smoothstep(.0, .45, foot.w) * (1. - smoothstep(.12, foot.w + .6, distance(p, foot.xyz)));
}


void fragment() {
	if (amount <= 0.0 || (streamer > .5 && night <= 0.)) {
		discard;
	}
	float dist = length(world - CAMERA_POSITION_WORLD);
	if (streamer > .5 && (dist > 27. || dist < .7)) {
		discard;
	}
	vec2 uv = UV;
	float lump = texture(billows, vec2(uv.x * 0.9 + seed * 7.0 + TIME * drift, uv.y * 0.5 + seed)).r;
	float wisp = texture(billows, vec2(uv.x * 2.1 - TIME * drift * 1.6 + seed * 3.0, uv.y * 1.3)).r;
	// A soft blob, heavy at the bottom, its top torn by the billows.
	float across = 1.0 - smoothstep(0.25, 0.5, abs(uv.x - 0.5) + (wisp - 0.5) * 0.12);
	float top = smoothstep(0.0, mix(0.75, 1.0, water), uv.y + (lump - 0.5) * 0.55 + (wisp - 0.5) * 0.2);
	// Its foot fades too, so where it meets the ground or the waves there's no
	// cut edge.
	float foot = 1.0 - smoothstep(0.7, 0.98, uv.y + (wisp - 0.5) * 0.1);
	float body = across * top * foot * mix(0.6, 1.0, lump);
	// Thick once the front has passed it.
	float passed = smoothstep(behind, behind + thicken, front);
	// Clear round the camera.
	float near = smoothstep(clear_near, clear_near + clear_span, length(world - CAMERA_POSITION_WORLD));
	if (streamer > .5) {
		near = smoothstep(.7, 2.6, dist) * (1. - smoothstep(12., 27., dist));
		vec2 flow = vec2(world.x * .16 + world.z * .08 - TIME * .16, uv.y + seed);
		// A second current runs inward against the wind at the Hollow's feet.
		float radius = distance(world, draw_point.xyz);
		float pull = 1. - smoothstep(.0, draw_point.w + .001, radius);
		float ripple = sin(radius * 4.7 + TIME * 5.6 + wisp * 4.);
		flow.x += pull * ripple * .37;
		body *= 1. + pull * (.45 + ripple * .92);
		float strand = texture(billows, flow + vec2(wisp * .14, lump * .24)).r;
		float parted_air = parted(wake, world) * parted(companion, world);
		vec3 route = companion.xyz - wake.xyz;
		float along = clamp(dot(world - wake.xyz, route) / max(dot(route, route), .01), 0., 1.);
		float lane = distance(world, wake.xyz + along * route);
		float keep = smoothstep(.15, .6, companion.w) * (1. - smoothstep(.32, 1.6, lane));
		body *= night * smoothstep(.16, .76, strand) * parted_air * (1.08 - keep * .63);
		body *= 1. - smoothstep(.26, .5, abs(uv.y - .56));
	}
	// Soft where it meets the ground and anything in it.
	float scene = texture(depth_texture, SCREEN_UV).r;
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float gap = -VERTEX.z - (-(at.z / at.w));
	float meet = smoothstep(0., mix(soft_edge, .42, streamer), -gap);
	vec2 rim = lantern_mist(world, wisp, TIME);
	body *= mix(.04, 1., rim.x);
	ALBEDO = colour.rgb;
	EMISSION = mix(glow.rgb, vec3(.088, .066, .17), night * (.32 + .54 * streamer));
	EMISSION += vec3(.28, .115, .032) * rim.y;
	ALPHA = clamp(body * passed * near * meet * thickness * amount * mix(1.0, 0.55, water), 0.0, 1.0);
}
