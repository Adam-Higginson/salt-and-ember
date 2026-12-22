// The surface seen from beneath: a bright, wind-torn window overhead where
// the sky comes through, and a dark mirror outside it. Light bends as it
// leaves the water, so past about 49 degrees none of it gets out.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://shaders/deep_sea.gdshaderinc"

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y += (deep_noise(vec3(at.xz * 0.23, TIME * 0.35)) - 0.5) * 0.9;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 sight = normalize(at - CAMERA_POSITION_WORLD);
	vec2 spot = at.xz;
	float a = brushed(vec3(spot * 0.33, TIME * 0.16));
	float b = brushed(vec3(spot.yx * 0.9 + 7.0, TIME * 0.27));
	vec3 facing = normalize(vec3((a - 0.5) * 0.75, -1.0, (b - 0.5) * 0.75));
	float square_on = dot(facing, -sight);
	float window = 1.0 - 1.33 * 1.33 * (1.0 - square_on * square_on);
	float through = smoothstep(-0.10, 0.26, window);
	float ridge = pow(1.0 - abs(a - b) * 1.8, 5.0);
	vec3 sky = mix(vec3(0.05, 0.25, 0.36), vec3(0.42, 0.86, 0.88), smoothstep(0.42, 0.72, a)) ;
	sky = mix(sky, vec3(0.84, 1.0, 0.94), smoothstep(0.80, 1.0, ridge) * 0.55) * surface_glow;
	vec3 mirror = mix(vec3(0.0015, 0.006, 0.012), vec3(0.004, 0.018, 0.026), smoothstep(0.45, 0.75, b));
	vec3 c = mix(mirror, sky, through) + vec3(0.8, 0.95, 1.3) * deep_flash * (0.4 + through);
	float away = smoothstep(45.0, 100.0, distance(at.xz, CAMERA_POSITION_WORLD.xz));
	ALBEDO = mix(through_water(c, at, CAMERA_POSITION_WORLD),
			deep_water(sight, CAMERA_POSITION_WORLD), away);
}
